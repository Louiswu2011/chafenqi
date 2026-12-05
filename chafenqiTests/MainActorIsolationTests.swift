//
//  MainActorIsolationTests.swift
//  chafenqiTests
//

import Combine
import XCTest
@testable import chafenqi

private struct ImmediateServices: CFQNUserServices {
    func checkPremium(token: String) async throws -> Bool { false }
    func premiumExpireTime(token: String) async throws -> TimeInterval { 0 }
    func fetchMaimai(token: String) async throws -> CFQNUser.Maimai {
        var m = CFQNUser.Maimai()
        m.info = [UserMaimaiPlayerInfoEntry(
            timestamp: 1, nickname: "N", trophy: "", rating: 1, maxRating: 1, stars: 0,
            charUrl: "", gradeUrl: "", playCount: 1, stats: "")]
        m.isNotEmpty = true
        return m
    }
    func fetchChunithm(token: String) async throws -> CFQNUser.Chunithm { CFQNUser.Chunithm() }
    func fetchRemoteOptions(token: String) async -> CFQRemoteOptions { CFQRemoteOptions() }
    func fetchUserId(token: String) async -> Int? { 7 }
}

private final class ThreadRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var values: [Bool] = []
    func record() {
        lock.lock(); values.append(Thread.isMainThread); lock.unlock()
    }
    var all: [Bool] { lock.lock(); defer { lock.unlock() }; return values }
}

@MainActor
final class MainActorIsolationTests: XCTestCase {
    private let cacheDirectory = makeTestCacheDirectory()
    private var shared: UserDefaults!
    private var cache: UserDefaults!
    private var names: [String] = []

    override func setUp() {
        super.setUp()
        names = ["iso-shared-\(UUID().uuidString)", "iso-cache-\(UUID().uuidString)"]
        shared = UserDefaults(suiteName: names[0])
        cache = UserDefaults(suiteName: names[1])
    }

    override func tearDown() {
        names.forEach { UserDefaults.standard.removePersistentDomain(forName: $0) }
        UserDefaults.standard.removeObject(forKey: "JWT")
        UserDefaults.standard.removeObject(forKey: "CFQUsername")
        try? FileManager.default.removeItem(at: cacheDirectory)
        super.tearDown()
    }

    private func makeUser() -> CFQNUser {
        let user = CFQNUser()
        user.services = ImmediateServices()
        user.jwtToken = "tok"
        user.username = "U"
        user.cacheDefaults = cache
        user.cacheDirectory = cacheDirectory
        user.sharedDefaults = shared
        return user
    }

    /// H6: views observing `maimai`, `userId` and friends must be told about changes directly.
    func testRefreshPublishesDataProperties() async throws {
        let user = makeUser()
        var maimaiValues: [String] = []
        var userIds: [Int] = []
        var cancellables = Set<AnyCancellable>()
        user.$maimai.sink { maimaiValues.append($0.info.last?.nickname ?? "") }.store(in: &cancellables)
        user.$userId.sink { userIds.append($0) }.store(in: &cancellables)
        user.$chunithm.sink { _ in }.store(in: &cancellables)
        user.$isPremium.sink { _ in }.store(in: &cancellables)

        try await user.refresh()

        XCTAssertEqual(maimaiValues.last, "N")
        XCTAssertEqual(userIds.last, 7)
    }

    /// H6: the heavy association step must not run on the main thread, on the real refresh path.
    func testRefreshPreparesOffMainThread() async throws {
        let user = makeUser()
        let recorder = ThreadRecorder()
        user.prepareObserver = { recorder.record() }

        try await user.refresh()

        XCTAssertEqual(recorder.all.count, 1)
        XCTAssertEqual(recorder.all, [false], "prepare ran on the main thread")
    }

    func testPrepareDetachedRunsOffMainThread() async {
        let recorder = ThreadRecorder()
        _ = await CFQNUser.prepareDetached(
            maimai: .init(), chunithm: .init(), songs: [], musics: [], username: "U",
            observer: { recorder.record() })
        XCTAssertEqual(recorder.all, [false])
    }

    func testDecodeCachesRoundTrips() async throws {
        var m = CFQNUser.Maimai()
        m.nickname = "abc"
        let mData = try JSONEncoder().encode(m)
        let cData = try JSONEncoder().encode(CFQNUser.Chunithm())
        let (dm, _, _) = try await CFQUserCache.load(
            file: cacheDirectory.appendingPathComponent(CFQUserCache.fileName),
            username: "user", generation: "", legacyMaimai: mData, legacyChunithm: cData)
        XCTAssertEqual(dm.nickname, "abc")
    }
}
