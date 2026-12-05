//
//  ConcurrentStartupRefreshTests.swift
//  chafenqiTests
//

import XCTest
@testable import chafenqi

/// Rendezvous barrier that returns `true` immediately once `target` callers arrive concurrently,
/// or `false` after `timeoutSeconds` if callers execute serially.
private actor ConcurrencyBarrier {
    private let target: Int
    private var arrived = 0
    private var waiters: [UUID: CheckedContinuation<Bool, Never>] = [:]
    private var didMeet = false

    init(target: Int) {
        self.target = target
    }

    func arriveAndWait(timeoutSeconds: Double = 0.8) async -> Bool {
        arrived += 1
        if arrived >= target {
            didMeet = true
            let pending = Array(waiters.values)
            waiters.removeAll()
            for cont in pending {
                cont.resume(returning: true)
            }
            return true
        }
        if didMeet {
            return true
        }
        let id = UUID()
        return await withCheckedContinuation { cont in
            waiters[id] = cont
            Task {
                try? await Task.sleep(nanoseconds: UInt64(timeoutSeconds * 1_000_000_000))
                self.timeout(id: id)
            }
        }
    }

    private func timeout(id: UUID) {
        if let cont = waiters.removeValue(forKey: id) {
            cont.resume(returning: false)
        }
    }
}

private actor ConcurrentRefreshServices: CFQNUserServices {
    private let barrier: ConcurrencyBarrier
    private(set) var results: [String: Bool] = [:]

    init(barrier: ConcurrencyBarrier) {
        self.barrier = barrier
    }

    private func meet(_ name: String) async {
        let met = await barrier.arriveAndWait()
        results[name] = met
    }

    func checkPremium(token: String) async throws -> Bool {
        await meet("checkPremium")
        return true
    }

    func premiumExpireTime(token: String) async throws -> TimeInterval {
        1_800_000_000
    }

    func fetchMaimai(token: String) async throws -> CFQNUser.Maimai {
        await meet("fetchMaimai")
        var mai = CFQNUser.Maimai()
        mai.info = [
            UserMaimaiPlayerInfoEntry(
                timestamp: 100, nickname: "mai-player", trophy: "", rating: 15000, maxRating: 15000,
                stars: 0, charUrl: "", gradeUrl: "", playCount: 10, stats: "")
        ]
        mai.isNotEmpty = true
        return mai
    }

    func fetchChunithm(token: String) async throws -> CFQNUser.Chunithm {
        await meet("fetchChunithm")
        var chu = CFQNUser.Chunithm()
        chu.info = [
            UserChunithmPlayerInfo(
                timestamp: 100, nickname: "chu-player", level: "1", trophy: "", plate: "", dan: 0,
                ribbon: 0, rating: 16.5, maxRating: 16.5, rawOverpower: 0, percentOverpower: 0,
                lastPlayedDate: 0, friendCode: "", currentGold: 0, totalGold: 0, playCount: 10,
                charName: "", charUrl: "", charRank: "", charExp: 0, charIllust: "",
                ghostStatue: 0, silverStatue: 0, goldStatue: 0, rainbowStatue: 0)
        ]
        chu.isNotEmpty = true
        return chu
    }

    func fetchRemoteOptions(token: String) async -> CFQRemoteOptions {
        await meet("fetchRemoteOptions")
        let options = CFQRemoteOptions()
        options.bindQQ = "123456"
        return options
    }

    func fetchUserId(token: String) async -> Int? {
        await meet("fetchUserId")
        return 42
    }
}

private actor StartupCacheServices: CFQNUserServices {
    private let barrier: ConcurrencyBarrier
    private let premiumOutcome: Result<(Bool, TimeInterval), Error>
    private(set) var checkPremiumArrivedConcurrently = false

    init(barrier: ConcurrencyBarrier, premiumOutcome: Result<(Bool, TimeInterval), Error>) {
        self.barrier = barrier
        self.premiumOutcome = premiumOutcome
    }

    func checkPremium(token: String) async throws -> Bool {
        checkPremiumArrivedConcurrently = await barrier.arriveAndWait()
        switch premiumOutcome {
        case .success(let value):
            return value.0
        case .failure(let error):
            throw error
        }
    }

    func premiumExpireTime(token: String) async throws -> TimeInterval {
        switch premiumOutcome {
        case .success(let value):
            return value.1
        case .failure(let error):
            throw error
        }
    }

    func fetchMaimai(token: String) async throws -> CFQNUser.Maimai { CFQNUser.Maimai() }
    func fetchChunithm(token: String) async throws -> CFQNUser.Chunithm { CFQNUser.Chunithm() }
    func fetchRemoteOptions(token: String) async -> CFQRemoteOptions { CFQRemoteOptions() }
    func fetchUserId(token: String) async -> Int? { 99 }
}

private actor VersionCheckRecorder {
    private(set) var outcomes: [String: Bool] = [:]
    func record(tag: String, met: Bool) {
        outcomes[tag] = met
    }
}

private actor SlidingConcurrencyTracker {
    private let expectedTotal: Int
    private let windowSize: Int
    private var started = 0
    private var inFlight = 0
    private(set) var maxInFlight = 0
    private var waiters: [UUID: CheckedContinuation<Void, Never>] = [:]
    private var waiterOrder: [UUID] = []

    init(expectedTotal: Int, windowSize: Int) {
        self.expectedTotal = expectedTotal
        self.windowSize = windowSize
    }

    func track<T: Sendable>(_ work: @Sendable () -> T) async -> T {
        started += 1
        inFlight += 1
        if inFlight > maxInFlight {
            maxInFlight = inFlight
        }

        if started == expectedTotal {
            releaseAll()
        } else {
            if inFlight >= windowSize, let oldest = waiterOrder.first {
                release(id: oldest)
            }
            let id = UUID()
            await withCheckedContinuation { cont in
                waiters[id] = cont
                waiterOrder.append(id)
                Task {
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                    self.release(id: id)
                }
            }
        }

        inFlight -= 1
        return work()
    }

    private func release(id: UUID) {
        if let cont = waiters.removeValue(forKey: id) {
            waiterOrder.removeAll { $0 == id }
            cont.resume()
        }
    }

    private func releaseAll() {
        let ids = waiterOrder
        waiterOrder.removeAll()
        for id in ids {
            if let cont = waiters.removeValue(forKey: id) {
                cont.resume()
            }
        }
    }
}

@MainActor
final class ConcurrentStartupRefreshTests: XCTestCase {
    private let cacheDirectory = makeTestCacheDirectory()
    private var shared: UserDefaults!
    private var cache: UserDefaults!
    private var suiteNames: [String] = []

    override func setUp() {
        super.setUp()
        let sharedName = "concurrent-shared-\(UUID().uuidString)"
        let cacheName = "concurrent-cache-\(UUID().uuidString)"
        suiteNames = [sharedName, cacheName]
        shared = UserDefaults(suiteName: sharedName)
        cache = UserDefaults(suiteName: cacheName)
        cache.set(try! JSONEncoder().encode(CFQNUser.Maimai()), forKey: "MaimaiCache")
        cache.set(try! JSONEncoder().encode(CFQNUser.Chunithm()), forKey: "ChunithmCache")
    }

    override func tearDown() {
        suiteNames.forEach { UserDefaults.standard.removePersistentDomain(forName: $0) }
        UserDefaults.standard.removeObject(forKey: "JWT")
        UserDefaults.standard.removeObject(forKey: "CFQUsername")
        try? FileManager.default.removeItem(at: cacheDirectory)
        super.tearDown()
    }

    private func makeUser(services: any CFQNUserServices) -> CFQNUser {
        let user = CFQNUser()
        user.services = services
        user.jwtToken = "tok-concurrent"
        user.username = "alice"
        user.cacheDefaults = cache
        user.cacheDirectory = cacheDirectory
        user.sharedDefaults = shared
        return user
    }

    func testRefreshFetchesBothGamesAndAccountDataConcurrently() async throws {
        let barrier = ConcurrencyBarrier(target: 5)
        let services = ConcurrentRefreshServices(barrier: barrier)
        let user = makeUser(services: services)

        try await user.refresh()

        let results = await services.results
        XCTAssertEqual(results["checkPremium"], true, "checkPremium did not run concurrently")
        XCTAssertEqual(results["fetchMaimai"], true, "fetchMaimai did not run concurrently")
        XCTAssertEqual(results["fetchChunithm"], true, "fetchChunithm did not run concurrently")
        XCTAssertEqual(results["fetchRemoteOptions"], true, "fetchRemoteOptions did not run concurrently")
        XCTAssertEqual(results["fetchUserId"], true, "fetchUserId did not run concurrently")

        XCTAssertTrue(user.isPremium)
        XCTAssertEqual(user.premiumUntil, 1_800_000_000)
        XCTAssertEqual(user.userId, 42)
        XCTAssertEqual(user.remoteOptions.bindQQ, "123456")
        XCTAssertEqual(user.maimai.nickname, "mai-player")
        XCTAssertEqual(user.chunithm.nickname, "chu-player")
    }

    func testPersistentDataVersionChecksRunConcurrently() async throws {
        let barrier = ConcurrencyBarrier(target: 2)
        let recorder = VersionCheckRecorder()
        let user = makeUser(services: StartupCacheServices(barrier: barrier, premiumOutcome: .success((false, 0))))
        let resources = try catalogFixture(id: 1)
        for (key, value) in resources { cache.set(value, forKey: key.rawValue) }
        cache.set("v1", forKey: "maimaiSongListVersion")
        cache.set("v1", forKey: "chunithmSongListVersion")
        let services = CFQPersistentData.Services(
            checkVersion: { tag in
                let met = await barrier.arriveAndWait()
                await recorder.record(tag: tag, met: met)
                return "v1"
            },
            fetch: { _ in
                XCTFail("should not download when versions match")
                throw URLError(.notConnectedToInternet)
            })
        _ = try await CFQPersistentData.loadFromCacheOrRefresh(user: user, services: services)

        let outcomes = await recorder.outcomes
        XCTAssertEqual(outcomes["maimai_song_list"], true, "maimai version check did not run concurrently")
        XCTAssertEqual(outcomes["chunithm_song_list"], true, "chunithm version check did not run concurrently")
    }

    func testCachedStartupRunsPremiumCheckAndPersistentLoadConcurrently() async throws {
        let barrier = ConcurrencyBarrier(target: 2)
        let services = StartupCacheServices(barrier: barrier, premiumOutcome: .success((true, 2_000_000_000)))
        let user = makeUser(services: services)

        var persistentArrivedConcurrently = false
        user.persistentDataLoader = { _ in
            persistentArrivedConcurrently = await barrier.arriveAndWait()
            return CFQPersistentData()
        }

        try await user.loadFromCache()

        let premiumArrived = await services.checkPremiumArrivedConcurrently
        XCTAssertTrue(premiumArrived, "resolvePremium did not overlap with persistentDataLoader")
        XCTAssertTrue(persistentArrivedConcurrently, "persistentDataLoader did not overlap with resolvePremium")
        XCTAssertTrue(user.isPremium)
        XCTAssertEqual(user.userId, 99)
    }

    func testCachedStartupInvalidTokenDoesNotWriteDataOrDefaults() async throws {
        let barrier = ConcurrencyBarrier(target: 2)
        let services = StartupCacheServices(barrier: barrier, premiumOutcome: .failure(CFQServerError.InvalidTokenError))
        let user = makeUser(services: services)

        let sampleSong = MaimaiSongData(
            musicId: 101, title: "Test Song", type: "DX", constants: [13.0], level: ["13"],
            charts: [], coverId: 101,
            basicInfo: .init(title: "Test Song", artist: "A", genre: "G", bpm: 120, version: 1, isNew: true))

        user.persistentDataLoader = { _ in
            _ = await barrier.arriveAndWait()
            let loaded = CFQPersistentData()
            loaded.maimai.songlist = [sampleSong]
            return loaded
        }

        do {
            try await user.loadFromCache()
            XCTFail("expected InvalidTokenError")
        } catch CFQServerError.InvalidTokenError {
        }

        XCTAssertTrue(user.data.maimai.songlist.isEmpty, "self.data must not be mutated when token is invalid")
        XCTAssertFalse(user.isPremium)
        XCTAssertEqual(user.premiumUntil, 0)
        XCTAssertNil(shared.object(forKey: "JWT"))
        XCTAssertNil(shared.object(forKey: "currentUser"))
    }

    func testRemoteOptionsFetchLimitsConcurrencyAndMapsAllFields() async {
        let tracker = SlidingConcurrencyTracker(expectedTotal: 7, windowSize: 3)

        let snapshot = await CFQRemoteOptions.fetchSnapshot(
            authToken: "tok-opt",
            maxConcurrency: 3,
            getBindQQ: { token in
                await tracker.track { "qq-\(token)" }
            },
            fetchOption: { _, param in
                await tracker.track {
                    switch param {
                    case "forwarding_fish": return "true"
                    case "forwarding_lxns": return "false"
                    case "rate_limiting": return "true"
                    case "maimai_fav_list": return "1,2,3"
                    case "chunithm_fav_list": return "4,5"
                    case "fish_token": return "fish-secret"
                    default: return ""
                    }
                }
            }
        )

        let peak = await tracker.maxInFlight
        XCTAssertEqual(peak, 3, "expected peak concurrency == 3, got \(peak)")
        XCTAssertEqual(snapshot.authToken, "tok-opt")
        XCTAssertEqual(snapshot.bindQQ, "qq-tok-opt")
        XCTAssertTrue(snapshot.forwardToFish)
        XCTAssertFalse(snapshot.forwardToLxns)
        XCTAssertTrue(snapshot.rateLimiting)
        XCTAssertEqual(snapshot.maimaiFavList, "1,2,3")
        XCTAssertEqual(snapshot.chunithmFavList, "4,5")
        XCTAssertEqual(snapshot.fishToken, "fish-secret")

        let applied = CFQRemoteOptions()
        applied.apply(snapshot)
        XCTAssertEqual(applied.authToken, "tok-opt")
        XCTAssertEqual(applied.bindQQ, "qq-tok-opt")
        XCTAssertTrue(applied.forwardToFish)
        XCTAssertFalse(applied.forwardToLxns)
        XCTAssertTrue(applied.rateLimiting)
        XCTAssertEqual(applied.maimaiFavList, "1,2,3")
        XCTAssertEqual(applied.chunithmFavList, "4,5")
        XCTAssertEqual(applied.fishToken, "fish-secret")
    }
}
