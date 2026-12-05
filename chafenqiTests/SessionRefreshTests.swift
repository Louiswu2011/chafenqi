//
//  SessionRefreshTests.swift
//  chafenqiTests
//

import XCTest
@testable import chafenqi

/// Services whose maimai fetch suspends until the test resumes it, so completion order is under test control.
private actor ControllableServices: CFQNUserServices {
    private var pending: [(token: String, cont: CheckedContinuation<CFQNUser.Maimai, Error>)] = []

    nonisolated func nickname(_ n: String) -> CFQNUser.Maimai {
        var m = CFQNUser.Maimai()
        m.info = [UserMaimaiPlayerInfoEntry(
            timestamp: 1, nickname: n, trophy: "", rating: 1, maxRating: 1, stars: 0,
            charUrl: "", gradeUrl: "", playCount: 1, stats: "")]
        m.isNotEmpty = true
        return m
    }

    func checkPremium(token: String) async throws -> Bool { false }
    func premiumExpireTime(token: String) async throws -> TimeInterval { 0 }
    func fetchMaimai(token: String) async throws -> CFQNUser.Maimai {
        try await withCheckedThrowingContinuation { cont in
            pending.append((token, cont))
        }
    }
    func fetchChunithm(token: String) async throws -> CFQNUser.Chunithm { CFQNUser.Chunithm() }
    func fetchRemoteOptions(token: String) async -> CFQRemoteOptions { CFQRemoteOptions() }
    func fetchUserId(token: String) async -> Int? { 1 }

    func pendingCount() -> Int { pending.count }

    func resume(at index: Int, nickname n: String) {
        let item = pending[index]
        item.cont.resume(returning: nickname(n))
    }
}

@MainActor
final class SessionRefreshTests: XCTestCase {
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
    }

    override func tearDown() {
        names.forEach { UserDefaults.standard.removePersistentDomain(forName: $0) }
        UserDefaults.standard.removeObject(forKey: "JWT")
        UserDefaults.standard.removeObject(forKey: "CFQUsername")
        try? FileManager.default.removeItem(at: cacheDirectory)
        super.tearDown()
    }

    private func makeUser(_ services: ControllableServices, token: String, name: String) -> CFQNUser {
        let user = CFQNUser()
        user.services = services
        user.jwtToken = token
        user.username = name
        user.cacheDefaults = cache
        user.cacheDirectory = cacheDirectory
        user.sharedDefaults = shared
        return user
    }

    private func waitForPending(_ s: ControllableServices, _ n: Int) async {
        for _ in 0..<500 {
            if await s.pendingCount() >= n { return }
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
        XCTFail("timed out waiting for \(n) pending requests")
    }

    private func isStale(_ error: Error) -> Bool {
        if case CFQNUserError.StaleRequest = error { return true }
        return false
    }

    func testRefreshCompletingAfterLogoutIsDiscarded() async throws {
        let s = ControllableServices()
        let user = makeUser(s, token: "tokA", name: "A")
        let task = Task { try await user.refresh() }
        await waitForPending(s, 1)

        user.logout(sharedDefaults: shared, cacheDefaults: cache)
        await s.resume(at: 0, nickname: "A")

        do {
            try await task.value
            XCTFail("expected StaleRequest")
        } catch {
            XCTAssertTrue(isStale(error), "\(error)")
        }
        XCTAssertTrue(user.maimai.info.isEmpty)
        XCTAssertFalse(user.maimai.isNotEmpty)
        XCTAssertNil(shared.object(forKey: "currentUser"))
        XCTAssertNil(shared.object(forKey: "JWT"))
        XCTAssertFalse(FileManager.default.fileExists(atPath: user.scoreCacheFile.path))
    }

    func testStaleRefreshOfAAfterSwitchToBDoesNotOverwriteB() async throws {
        let s = ControllableServices()
        let user = makeUser(s, token: "tokA", name: "A")
        let taskA = Task { try await user.refresh() }
        await waitForPending(s, 1)

        user.logout(sharedDefaults: shared, cacheDefaults: cache)
        user.jwtToken = "tokB"
        user.username = "B"
        let taskB = Task { try await user.refresh() }
        await waitForPending(s, 2)
        await s.resume(at: 1, nickname: "B")
        try await taskB.value

        await s.resume(at: 0, nickname: "A")
        do {
            try await taskA.value
            XCTFail("expected StaleRequest")
        } catch {
            XCTAssertTrue(isStale(error), "\(error)")
        }

        XCTAssertEqual(user.maimai.nickname, "B")
        XCTAssertEqual(shared.string(forKey: "currentUser"), "B")
        XCTAssertEqual(shared.string(forKey: "JWT"), "tokB")
        let cached = try JSONDecoder().decode(CFQUserCache.Snapshot.self, from: Data(contentsOf: user.scoreCacheFile))
        XCTAssertEqual(cached.username, "B")
        XCTAssertEqual(cached.maimai.nickname, "B")
        XCTAssertEqual(cached.chunithm.nickname, "B")
    }

    func testOlderRefreshFinishingLastIsDiscarded() async throws {
        let s = ControllableServices()
        let user = makeUser(s, token: "tok", name: "A")
        let r1 = Task { try await user.refresh() }
        await waitForPending(s, 1)
        let r2 = Task { try await user.refresh() }
        await waitForPending(s, 2)

        await s.resume(at: 1, nickname: "second")
        try await r2.value
        await s.resume(at: 0, nickname: "first")
        do {
            try await r1.value
            XCTFail("expected StaleRequest")
        } catch {
            XCTAssertTrue(isStale(error), "\(error)")
        }

        XCTAssertEqual(user.maimai.nickname, "second")
        let cached = try JSONDecoder().decode(CFQUserCache.Snapshot.self, from: Data(contentsOf: user.scoreCacheFile))
        XCTAssertEqual(cached.maimai.nickname, "second")
    }

    func testWidgetSyncDuringLogoutWritesNothing() async throws {
        let s = ControllableServices()
        let user = makeUser(s, token: "tok", name: "A")
        // Cover download suspends until released, giving logout a chance to interleave.
        let gate = AsyncGate()
        user.imageLoader = { _ in
            await gate.wait()
            return Data([1])
        }
        let recent = UserMaimaiRecentScoreEntry(
            timestamp: 1, musicId: 1, difficulty: "master", type: "dx", achievements: 98,
            newRecord: false, dxScore: 0, judgeStatus: "", syncStatus: "",
            noteTap: [], noteHold: [], noteSlide: [], noteTouch: [], noteBreak: [],
            maxCombo: "", maxSync: "", players: [])
        user.maimai.recent = [recent]

        let controller = WidgetDataController(storeURL: URL(fileURLWithPath: "/dev/null"))
        let task = Task { try await user.syncWidget(controller: controller) }
        await gate.waitUntilWaiting()

        user.logout(sharedDefaults: shared, cacheDefaults: cache)
        await gate.open()
        try await task.value

        let context = controller.container.newBackgroundContext()
        var count = -1
        context.performAndWait {
            count = (try? context.count(for: WidgetUser.fetchRequest())) ?? -1
        }
        XCTAssertEqual(count, 0)
    }
}

private actor AsyncGate {
    private var waiters: [CheckedContinuation<Void, Never>] = []
    private var isOpen = false

    func wait() async {
        if isOpen { return }
        await withCheckedContinuation { waiters.append($0) }
    }

    func waitUntilWaiting() async {
        for _ in 0..<500 {
            if !waiters.isEmpty { return }
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
    }

    func open() {
        isOpen = true
        waiters.forEach { $0.resume() }
        waiters = []
    }
}
