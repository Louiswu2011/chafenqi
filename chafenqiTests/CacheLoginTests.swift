//
//  CacheLoginTests.swift
//  chafenqiTests
//

import XCTest
@testable import chafenqi

/// Premium check outcomes are scripted per call; a `.suspend` outcome waits until `release()`.
private actor ScriptedServices: CFQNUserServices {
    enum Outcome {
        case value(Bool, until: TimeInterval)
        case fail(Error)
        case suspend(Bool, until: TimeInterval)
    }
    private var script: [Outcome]
    private var waiter: CheckedContinuation<Void, Never>?
    private var suspendedCount = 0
    private(set) var premiumCalls = 0
    private var untilForCall: TimeInterval = 0

    init(_ script: [Outcome]) { self.script = script }

    func checkPremium(token: String) async throws -> Bool {
        premiumCalls += 1
        let outcome = script.isEmpty ? Outcome.fail(URLError(.notConnectedToInternet)) : script.removeFirst()
        switch outcome {
        case .value(let p, let until):
            untilForCall = until
            return p
        case .fail(let e):
            throw e
        case .suspend(let p, let until):
            untilForCall = until
            suspendedCount += 1
            await withCheckedContinuation { waiter = $0 }
            return p
        }
    }
    func premiumExpireTime(token: String) async throws -> TimeInterval { untilForCall }
    func fetchMaimai(token: String) async throws -> CFQNUser.Maimai { CFQNUser.Maimai() }
    func fetchChunithm(token: String) async throws -> CFQNUser.Chunithm { CFQNUser.Chunithm() }
    func fetchRemoteOptions(token: String) async -> CFQRemoteOptions { CFQRemoteOptions() }
    func fetchUserId(token: String) async -> Int? { 7 }

    func isSuspended() -> Bool { waiter != nil }
    func release() { waiter?.resume(); waiter = nil }
}

@MainActor
final class CacheLoginTests: XCTestCase {
    private var shared: UserDefaults!
    private var cache: UserDefaults!
    private var names: [String] = []

    override func setUp() {
        super.setUp()
        let a = "test-shared-\(UUID().uuidString)"
        let b = "test-cache-\(UUID().uuidString)"
        names = [a, b]
        shared = UserDefaults(suiteName: a)
        cache = UserDefaults(suiteName: b)
        cache.set(try! JSONEncoder().encode(CFQNUser.Maimai()), forKey: "MaimaiCache")
        cache.set(try! JSONEncoder().encode(CFQNUser.Chunithm()), forKey: "ChunithmCache")
    }

    override func tearDown() {
        names.forEach { UserDefaults.standard.removePersistentDomain(forName: $0) }
        // CFQNUser's @AppStorage properties write to .standard even in tests.
        UserDefaults.standard.removeObject(forKey: "JWT")
        UserDefaults.standard.removeObject(forKey: "CFQUsername")
        super.tearDown()
    }

    private func makeUser(_ services: ScriptedServices) -> CFQNUser {
        let user = CFQNUser()
        user.services = services
        user.jwtToken = "tok"
        user.username = "A"
        user.cacheDefaults = cache
        user.sharedDefaults = shared
        user.persistentDataLoader = { _ in CFQPersistentData() }
        return user
    }

    private var future: TimeInterval { Date().timeIntervalSince1970 + 86400 }
    private var past: TimeInterval { Date().timeIntervalSince1970 - 86400 }

    // MARK: H4: offline start

    func testOfflinePremiumCheckKeepsCachedSessionAndInfersPremium() async throws {
        let until = future
        cache.set(until, forKey: "cachedPremiumUntil")
        let user = makeUser(ScriptedServices([.fail(URLError(.notConnectedToInternet))]))

        try await user.loadFromCache()

        XCTAssertTrue(user.isPremium)
        XCTAssertEqual(user.premiumUntil, until)
    }

    func testOfflineWithExpiredCachedPremiumIsNotPremium() async throws {
        cache.set(past, forKey: "cachedPremiumUntil")
        let user = makeUser(ScriptedServices([.fail(URLError(.timedOut))]))

        try await user.loadFromCache()

        XCTAssertFalse(user.isPremium)
    }

    func testInvalidTokenIsStillThrownAndWritesNothing() async throws {
        let user = makeUser(ScriptedServices([.fail(CFQServerError.InvalidTokenError)]))

        do {
            try await user.loadFromCache()
            XCTFail("expected InvalidTokenError")
        } catch CFQServerError.InvalidTokenError {
        }
        XCTAssertFalse(user.isPremium)
        XCTAssertEqual(user.premiumUntil, 0)
        XCTAssertEqual(user.userId, 0)
        XCTAssertNil(shared.object(forKey: "currentUser"))
        XCTAssertNil(shared.object(forKey: "JWT"))
        XCTAssertEqual(cache.double(forKey: "cachedPremiumUntil"), 0)
    }

    func testCommitStoresPremiumUntilAndLogoutClearsIt() async throws {
        let until = future
        let user = makeUser(ScriptedServices([.value(true, until: until)]))
        try await user.loadFromCache()
        XCTAssertEqual(cache.double(forKey: "cachedPremiumUntil"), until)

        user.logout(sharedDefaults: shared, cacheDefaults: cache)
        XCTAssertEqual(cache.double(forKey: "cachedPremiumUntil"), 0)
    }

    // MARK: Background retry

    func testBackgroundRetryUpdatesPremiumAfterOfflineStart() async throws {
        let until = future
        let s = ScriptedServices([.fail(URLError(.notConnectedToInternet)), .value(true, until: until)])
        let user = makeUser(s)

        try await user.loadFromCache()
        XCTAssertFalse(user.isPremium)
        await user.premiumRetryTask?.value

        XCTAssertTrue(user.isPremium)
        XCTAssertEqual(user.premiumUntil, until)
        XCTAssertEqual(cache.double(forKey: "cachedPremiumUntil"), until)
    }

    func testBackgroundRetryDoesNotBlockLoadFromCache() async throws {
        let s = ScriptedServices([.fail(URLError(.notConnectedToInternet)), .suspend(true, until: future)])
        let user = makeUser(s)

        try await user.loadFromCache()   // returns although the retry is still suspended
        for _ in 0..<500 {
            if await s.isSuspended() { break }
            try await Task.sleep(nanoseconds: 5_000_000)
        }
        let suspended = await s.isSuspended()
        XCTAssertTrue(suspended)
        await s.release()
        await user.premiumRetryTask?.value
    }

    func testBackgroundRetryFailureIsSilent() async throws {
        let s = ScriptedServices([.fail(URLError(.notConnectedToInternet)), .fail(URLError(.timedOut))])
        let user = makeUser(s)

        try await user.loadFromCache()
        await user.premiumRetryTask?.value

        XCTAssertFalse(user.isPremium)
    }

    func testBackgroundRetryAfterLogoutWritesNothing() async throws {
        let s = ScriptedServices([.fail(URLError(.notConnectedToInternet)), .suspend(true, until: future)])
        let user = makeUser(s)

        try await user.loadFromCache()
        for _ in 0..<500 {
            if await s.isSuspended() { break }
            try await Task.sleep(nanoseconds: 5_000_000)
        }
        user.logout(sharedDefaults: shared, cacheDefaults: cache)
        await s.release()
        await user.premiumRetryTask?.value

        XCTAssertFalse(user.isPremium)
        XCTAssertEqual(user.premiumUntil, 0)
        XCTAssertEqual(cache.double(forKey: "cachedPremiumUntil"), 0)
    }

    // MARK: Song list update fallback

    private struct DownloadFailed: Error {}

    func testFailedSongListUpdateFallsBackToCacheAndKeepsVersion() async throws {
        let user = makeUser(ScriptedServices([]))
        user.maimaiSongListVersion = "v1"
        user.chunithmSongListVersion = "v1"
        var loadedFromCache = false

        _ = try await CFQPersistentData.loadFromCacheOrRefresh(
            user: user,
            checkVersion: { _ in "v2" },
            hasCache: { true },
            download: { _ in throw DownloadFailed() },
            loadCache: { _ in loadedFromCache = true })

        XCTAssertTrue(loadedFromCache)
        XCTAssertEqual(user.maimaiSongListVersion, "v1")
        XCTAssertEqual(user.chunithmSongListVersion, "v1")
    }

    func testFailedSongListUpdateWithoutCacheThrows() async throws {
        let user = makeUser(ScriptedServices([]))
        user.maimaiSongListVersion = "v1"

        do {
            _ = try await CFQPersistentData.loadFromCacheOrRefresh(
                user: user,
                checkVersion: { _ in "v2" },
                hasCache: { false },
                download: { _ in throw DownloadFailed() },
                loadCache: { _ in XCTFail("no cache to load") })
            XCTFail("expected error")
        } catch is DownloadFailed {
        }
        XCTAssertEqual(user.maimaiSongListVersion, "v1")
    }

    func testSuccessfulSongListUpdateStoresNewVersion() async throws {
        let user = makeUser(ScriptedServices([]))
        user.maimaiSongListVersion = "v1"

        _ = try await CFQPersistentData.loadFromCacheOrRefresh(
            user: user,
            checkVersion: { _ in "v2" },
            hasCache: { true },
            download: { _ in },
            loadCache: { _ in XCTFail("should use the download") })

        XCTAssertEqual(user.maimaiSongListVersion, "v2")
        XCTAssertEqual(user.chunithmSongListVersion, "v2")
    }
}
