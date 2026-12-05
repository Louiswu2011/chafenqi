//
//  CacheLoginTests.swift
//  chafenqiTests
//

import Testing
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
    private let cacheDirectory = makeTestCacheDirectory()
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
        try? FileManager.default.removeItem(at: cacheDirectory)
        super.tearDown()
    }

    private func makeUser(_ services: ScriptedServices) -> CFQNUser {
        let user = CFQNUser()
        user.services = services
        user.jwtToken = "tok"
        user.username = "A"
        user.cacheDefaults = cache
        user.cacheDirectory = cacheDirectory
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

}

func makeTestCacheDirectory() -> URL {
    FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
}

func catalogFixture(id: Int) throws -> [CFQPersistentData.Resource: Data] {
    let song = MaimaiSongData(
        musicId: id, title: "Mai", type: "DX", constants: [10], level: ["10"], charts: [], coverId: id,
        basicInfo: .init(title: "Mai", artist: "A", genre: "G", bpm: 140, version: id, isNew: true))
    let chart = ChunithmMusicData.Charts.Chart(enabled: true, constant: 10, level: "10", charter: nil)
    let music = ChunithmMusicData(
        musicID: id, title: "Chu", artist: "A", genre: "G", bpm: 150, from: "C",
        charts: .init(
            basic: chart, advanced: chart, expert: chart, master: chart, ultima: chart,
            worldsend: .init(enabled: false, constant: 0, level: "", charter: nil, wetype: nil, wediff: 0)))
    let encoder = JSONEncoder()
    return [
        .maimaiSongs: try encoder.encode([song]),
        .maimaiVersions: try encoder.encode([MaimaiVersionData(id: id, title: "Version", version: id)]),
        .maimaiGenres: try encoder.encode([MaimaiGenreData(id: id, title: "Genre", genre: "G")]),
        .chunithmMusics: try encoder.encode([music])
    ]
}

private actor CatalogFetchGate {
    private var blocked: CheckedContinuation<Void, Never>?
    private var observer: CheckedContinuation<Void, Never>?

    func wait() async {
        await withCheckedContinuation {
            blocked = $0
            observer?.resume()
            observer = nil
        }
    }

    func waitUntilBlocked() async {
        if blocked == nil {
            await withCheckedContinuation { observer = $0 }
        }
    }

    func release() {
        blocked?.resume()
        blocked = nil
    }
}

@MainActor
@Suite(.serialized)
struct FileCacheRegressionTests {
    private enum DownloadError: Error { case offline }

    private func makeUser(directory: URL, defaults: UserDefaults) -> CFQNUser {
        let user = CFQNUser()
        user.cacheDefaults = defaults
        user.cacheDirectory = directory
        user.sharedDefaults = defaults
        user.services = ScriptedServices([.value(false, until: 0)])
        user.persistentDataLoader = { _ in CFQPersistentData() }
        return user
    }

    private func withCache(_ body: (URL, UserDefaults) async throws -> Void) async throws {
        let suite = "file-cache-\(UUID().uuidString)"
        let directory = makeTestCacheDirectory()
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer {
            try? FileManager.default.removeItem(at: directory)
            defaults.removePersistentDomain(forName: suite)
        }
        try await body(directory, defaults)
    }

    private func catalogServices(
        id: Int, fail: CFQPersistentData.Resource? = nil, corrupt: CFQPersistentData.Resource? = nil
    ) throws -> CFQPersistentData.Services {
        let resources = try catalogFixture(id: id)
        return .init(
            checkVersion: { tag in tag == "maimai_song_list" ? "mai-\(id)" : "chu-\(id)" },
            fetch: { resource in
                if resource == fail { throw DownloadError.offline }
                if resource == corrupt { return Data("corrupt".utf8) }
                return try #require(resources[resource])
            })
    }

    private var offline: CFQPersistentData.Services {
        .init(checkVersion: { _ in nil }, fetch: { _ in throw DownloadError.offline })
    }

    private func expectCatalog(_ catalog: CFQPersistentData, id: Int) {
        #expect(catalog.maimai.songlist.map(\.musicId) == [id])
        #expect(catalog.maimai.versionList.map(\.id) == [id])
        #expect(catalog.maimai.genreList.map(\.id) == [id])
        #expect(catalog.chunithm.musics.map(\.musicID) == [id])
        #expect(catalog.maimai.levelList == ["10"])
        #expect(!catalog.chunithm.mapData.isEmpty)
        #expect(catalog.maimaiVersion == "mai-\(id)")
        #expect(catalog.chunithmVersion == "chu-\(id)")
    }

    @Test
    func slimScoreMigrationRemovesBothLegacyKeys() async throws {
        try await withCache { directory, defaults in
            var mai = CFQNUser.Maimai()
            mai.isNotEmpty = true
            var chu = CFQNUser.Chunithm()
            chu.isNotEmpty = true
            defaults.set(try JSONEncoder().encode(CFQUserCache.MaimaiCachePayload(mai)), forKey: "MaimaiCache")
            defaults.set(try JSONEncoder().encode(CFQUserCache.ChunithmCachePayload(chu)), forKey: "ChunithmCache")

            let user = makeUser(directory: directory, defaults: defaults)
            try await user.loadFromCache()

            #expect(defaults.object(forKey: "MaimaiCache") == nil)
            #expect(defaults.object(forKey: "ChunithmCache") == nil)
            let restarted = makeUser(directory: directory, defaults: defaults)
            try await restarted.loadFromCache()
            #expect(restarted.maimai.isNotEmpty)
            #expect(restarted.chunithm.isNotEmpty)
        }
    }

    @Test
    func logoutInvalidatesOldScoreFileAndLegacyKeys() async throws {
        try await withCache { directory, defaults in
            let user = makeUser(directory: directory, defaults: defaults)
            try await user.refresh()
            let oldUsername = user.username
            let oldBytes = try Data(contentsOf: user.scoreCacheFile)
            defaults.set(Data("old mai".utf8), forKey: "MaimaiCache")
            defaults.set(Data("old chu".utf8), forKey: "ChunithmCache")

            user.logout()

            #expect(defaults.object(forKey: "MaimaiCache") == nil)
            #expect(defaults.object(forKey: "ChunithmCache") == nil)
            #expect(!FileManager.default.fileExists(atPath: user.scoreCacheFile.path))

            // Simulate a file left behind when deletion fails.
            try oldBytes.write(to: user.scoreCacheFile)
            let restarted = makeUser(directory: directory, defaults: defaults)
            restarted.username = oldUsername
            defer { restarted.username = "" }
            await #expect(throws: CocoaError.self) { try await restarted.loadFromCache() }
        }
    }

    @Test
    func anotherAccountCannotReadAValidScoreSnapshot() async throws {
        try await withCache { directory, defaults in
            let user = makeUser(directory: directory, defaults: defaults)
            try await user.refresh()
            let data = try Data(contentsOf: user.scoreCacheFile)
            let snapshot = try JSONDecoder().decode(CFQUserCache.Snapshot.self, from: data)

            await #expect(throws: CocoaError.self) {
                try await CFQUserCache.load(
                    file: user.scoreCacheFile, username: "other-\(UUID().uuidString)", generation: snapshot.generation,
                    legacyMaimai: JSONEncoder().encode(snapshot.maimai),
                    legacyChunithm: JSONEncoder().encode(snapshot.chunithm))
            }
        }
    }

    @Test(arguments: [
        CFQPersistentData.Resource.maimaiVersions, .maimaiGenres, .chunithmMusics
    ])
    func downloadFailureKeepsCompleteOldSnapshot(failed: CFQPersistentData.Resource) async throws {
        try await withCache { directory, defaults in
            let user = makeUser(directory: directory, defaults: defaults)
            let old = try await CFQPersistentData.forceRefresh(user: user, services: catalogServices(id: 1))
            expectCatalog(old, id: 1)
            let file = directory.appendingPathComponent(CFQPersistentData.fileName)
            let original = try Data(contentsOf: file)

            let fallback = try await CFQPersistentData.loadFromCacheOrRefresh(
                user: user, services: catalogServices(id: 2, fail: failed))
            expectCatalog(fallback, id: 1)
            #expect(try Data(contentsOf: file) == original)
            let restarted = makeUser(directory: directory, defaults: defaults)
            expectCatalog(try await CFQPersistentData.loadFromCacheOrRefresh(user: restarted, services: offline), id: 1)
        }
    }

    @Test
    func malformedSuccessfulResponseCannotReplaceSnapshot() async throws {
        try await withCache { directory, defaults in
            let user = makeUser(directory: directory, defaults: defaults)
            _ = try await CFQPersistentData.forceRefresh(user: user, services: catalogServices(id: 1))
            let broken = try catalogServices(id: 2, corrupt: .chunithmMusics)
            await #expect(throws: DecodingError.self) {
                try await CFQPersistentData.forceRefresh(user: user, services: broken)
            }
            let restarted = makeUser(directory: directory, defaults: defaults)
            expectCatalog(try await CFQPersistentData.loadFromCacheOrRefresh(user: restarted, services: offline), id: 1)
        }
    }

    @Test
    func damagedSongCacheFallsBackToDownloadWithoutAVersionCheck() async throws {
        try await withCache { directory, defaults in
            let user = makeUser(directory: directory, defaults: defaults)
            _ = try await CFQPersistentData.forceRefresh(user: user, services: catalogServices(id: 1))
            let file = directory.appendingPathComponent(CFQPersistentData.fileName)
            try Data("corrupt snapshot".utf8).write(to: file)
            let resources = try catalogFixture(id: 2)
            let services = CFQPersistentData.Services(
                checkVersion: { _ in nil }, fetch: { try #require(resources[$0]) })
            let repaired = try await CFQPersistentData.loadFromCacheOrRefresh(user: user, services: services)
            #expect(repaired.maimai.songlist.map(\.musicId) == [2])
            #expect(repaired.chunithm.musics.map(\.musicID) == [2])
            #expect(repaired.maimaiVersion.isEmpty && repaired.chunithmVersion.isEmpty)
            let restarted = makeUser(directory: directory, defaults: defaults)
            let reloaded = try await CFQPersistentData.loadFromCacheOrRefresh(user: restarted, services: offline)
            #expect(reloaded.maimai.songlist.map(\.musicId) == [2])
        }
    }

    @Test
    func legacyCatalogMigrationPersistsBothVersionsAndEveryResource() async throws {
        try await withCache { directory, defaults in
            let keys = try catalogFixture(id: 1)
            keys.forEach { defaults.set($0.value, forKey: $0.key.rawValue) }
            defaults.set("mai-1", forKey: "maimaiSongListVersion")
            defaults.set("chu-1", forKey: "chunithmSongListVersion")
            defaults.set(Data("old map".utf8), forKey: "chartIDMap")

            let user = makeUser(directory: directory, defaults: defaults)
            let migrated = try await CFQPersistentData.loadFromCacheOrRefresh(user: user, services: offline)
            expectCatalog(migrated, id: 1)
            #expect(migrated.chunithm.mapData != Data("old map".utf8))
            for key in keys.keys { #expect(defaults.object(forKey: key.rawValue) == nil) }
            #expect(defaults.object(forKey: "maimaiSongListVersion") == nil)
            #expect(defaults.object(forKey: "chunithmSongListVersion") == nil)
            #expect(defaults.object(forKey: "chartIDMap") == nil)

            let restarted = makeUser(directory: directory, defaults: defaults)
            expectCatalog(try await CFQPersistentData.loadFromCacheOrRefresh(user: restarted, services: offline), id: 1)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func forceRefreshSupersedesStartupDownload() async throws {
        try await withCache { directory, defaults in
            let user = makeUser(directory: directory, defaults: defaults)
            let gate = CatalogFetchGate()
            let starting = try catalogServices(id: 1)
            let delayed = CFQPersistentData.Services(checkVersion: starting.checkVersion, fetch: { resource in
                if resource == .chunithmMusics { await gate.wait() }
                return try await starting.fetch(resource)
            })
            let startup = Task { try await CFQPersistentData.loadFromCacheOrRefresh(user: user, services: delayed) }
            await gate.waitUntilBlocked()

            let forceResult = await Task {
                try await CFQPersistentData.forceRefresh(user: user, services: catalogServices(id: 2))
            }.result
            await gate.release()
            expectCatalog(try forceResult.get(), id: 2)
            expectCatalog(try await startup.value, id: 2)
            let restarted = makeUser(directory: directory, defaults: defaults)
            expectCatalog(try await CFQPersistentData.loadFromCacheOrRefresh(user: restarted, services: offline), id: 2)
        }
    }
}
