//
//  UserCacheSlimmingTests.swift
//  chafenqiTests
//

import XCTest
@testable import chafenqi

private struct SlimTestServices: CFQNUserServices {
    func checkPremium(token: String) async throws -> Bool { true }
    func premiumExpireTime(token: String) async throws -> TimeInterval { 1_900_000_000 }
    func fetchMaimai(token: String) async throws -> CFQNUser.Maimai { CFQNUser.Maimai() }
    func fetchChunithm(token: String) async throws -> CFQNUser.Chunithm { CFQNUser.Chunithm() }
    func fetchRemoteOptions(token: String) async -> CFQRemoteOptions { CFQRemoteOptions() }
    func fetchUserId(token: String) async -> Int? { 7 }
}

@MainActor
final class UserCacheSlimmingTests: XCTestCase {
    private let cacheDirectory = makeTestCacheDirectory()
    private var shared: UserDefaults!
    private var cache: UserDefaults!
    private var suiteNames: [String] = []

    override func setUp() {
        super.setUp()
        let sharedName = "slim-shared-\(UUID().uuidString)"
        let cacheName = "slim-cache-\(UUID().uuidString)"
        suiteNames = [sharedName, cacheName]
        shared = UserDefaults(suiteName: sharedName)
        cache = UserDefaults(suiteName: cacheName)
    }

    override func tearDown() {
        suiteNames.forEach { UserDefaults.standard.removePersistentDomain(forName: $0) }
        UserDefaults.standard.removeObject(forKey: "JWT")
        UserDefaults.standard.removeObject(forKey: "CFQUsername")
        try? FileManager.default.removeItem(at: cacheDirectory)
        super.tearDown()
    }

    // MARK: Fixtures

    private func makeMaimaiSongs() -> [MaimaiSongData] {
        [
            MaimaiSongData(
                musicId: 1001, title: "Past Song", type: "SD",
                constants: [10.0, 11.0, 12.0, 13.7, 14.2],
                level: ["10", "11", "12", "13+", "14"],
                charts: [.init(notes: [100, 10, 5, 0, 2], charter: "C1")],
                coverId: 1001,
                basicInfo: .init(title: "Past Song", artist: "Artist A", genre: "POPS", bpm: 150, version: 1, isNew: false)
            ),
            MaimaiSongData(
                musicId: 2002, title: "New Song", type: "DX",
                constants: [10.0, 11.0, 12.5, 14.3, 14.8],
                level: ["10", "11", "12+", "14", "14+"],
                charts: [.init(notes: [200, 20, 10, 5, 4], charter: "C2")],
                coverId: 2002,
                basicInfo: .init(title: "New Song", artist: "Artist B", genre: "maimai", bpm: 180, version: 2, isNew: true)
            )
        ]
    }

    private func makeChunithmSongs() -> [ChunithmMusicData] {
        func chart(_ level: String, _ constant: Double) -> ChunithmMusicData.Charts.Chart {
            .init(enabled: true, constant: constant, level: level, charter: "Charter")
        }
        return [
            ChunithmMusicData(
                musicID: 3001, title: "Chu Best Song", artist: "Artist C", genre: "ORIGINAL", bpm: 175, from: "VERSE",
                charts: .init(
                    basic: chart("5", 5.0), advanced: chart("8", 8.0), expert: chart("11+", 11.8),
                    master: chart("14", 14.4), ultima: chart("", 0.0),
                    worldsend: .init(enabled: false, constant: 0, level: "", charter: nil, wetype: nil, wediff: 0))
            ),
            ChunithmMusicData(
                musicID: 3002, title: "Chu New Song", artist: "Artist D", genre: "GEKIMAI", bpm: 200, from: "VERSE",
                charts: .init(
                    basic: chart("6", 6.0), advanced: chart("9", 9.0), expert: chart("12", 12.2),
                    master: chart("14+", 14.7), ultima: chart("", 0.0),
                    worldsend: .init(enabled: false, constant: 0, level: "", charter: nil, wetype: nil, wediff: 0))
            )
        ]
    }

    private func makeFullPreparedPair() -> (
        maimai: CFQNUser.Maimai, chunithm: CFQNUser.Chunithm,
        songs: [MaimaiSongData], musics: [ChunithmMusicData]
    ) {
        let songs = makeMaimaiSongs()
        let musics = makeChunithmSongs()

        var mai = CFQNUser.Maimai()
        mai.info = [
            UserMaimaiPlayerInfoEntry(
                timestamp: 1_700_000_000, nickname: "MaiTester", trophy: "T", rating: 15000,
                maxRating: 15100, stars: 5, charUrl: "", gradeUrl: "", playCount: 100, stats: "")
        ]
        mai.best = [
            UserMaimaiBestScoreEntry(
                musicId: 1001, levelIndex: 3, type: "SD", achievements: 100.6, dxScore: 2000,
                judgeStatus: "app", syncStatus: "fdx", lastModified: 1_700_000_000, associatedSong: nil),
            UserMaimaiBestScoreEntry(
                musicId: 2002, levelIndex: 3, type: "DX", achievements: 100.2, dxScore: 2100,
                judgeStatus: "fc", syncStatus: "fs", lastModified: 1_700_000_100, associatedSong: nil)
        ]
        mai.recent = [
            UserMaimaiRecentScoreEntry(
                timestamp: 1_700_000_200, musicId: 2002, difficulty: "master", type: "DX",
                achievements: 100.2, newRecord: true, dxScore: 2100, judgeStatus: "ap", syncStatus: "fs",
                noteTap: ["100", "1", "0", "0", "0"], noteHold: ["10"], noteSlide: ["5"],
                noteTouch: ["2"], noteBreak: ["4"], maxCombo: "120/120", maxSync: "0/0",
                players: ["P1"], associatedSong: nil)
        ]
        mai.isNotEmpty = true

        var chu = CFQNUser.Chunithm()
        chu.info = [
            UserChunithmPlayerInfo(
                timestamp: 1_700_000_000, nickname: "ChuTester", level: "50", trophy: "T", plate: "P",
                dan: 1, ribbon: 1, rating: 16.5, maxRating: 16.6, rawOverpower: 10000, percentOverpower: 99.5,
                lastPlayedDate: 1_700_000_000, friendCode: "123", currentGold: 100, totalGold: 1000,
                playCount: 50, charName: "C", charUrl: "", charRank: "10", charExp: 0, charIllust: "",
                ghostStatue: 0, silverStatue: 0, goldStatue: 0, rainbowStatue: 0)
        ]
        chu.best = [
            UserChunithmBestScoreEntry(
                musicId: 3001, levelIndex: 3, score: 1_008_500, rankIndex: 12,
                clearStatus: "clear", judgeStatus: "alljustice", chainStatus: "",
                lastModified: 1_700_000_000, associatedSong: nil),
            UserChunithmBestScoreEntry(
                musicId: 3002, levelIndex: 3, score: 1_007_000, rankIndex: 11,
                clearStatus: "clear", judgeStatus: "fullcombo", chainStatus: "",
                lastModified: 1_700_000_100, associatedSong: nil)
        ]
        chu.recent = [
            UserChunithmRecentScoreEntry(
                timestamp: 1_700_000_300, musicId: 3002, difficulty: "master", score: 1_007_000,
                newRecord: true, judgeCritical: 1000, judgeJustice: 10, judgeAttack: 1, judgeMiss: 0,
                noteTap: "90%", noteHold: "100%", noteSlide: "100%", noteAir: "100%", noteFlick: "100%",
                rankIndex: 11, clearStatus: "clear", judgeStatus: "fullcombo", chainStatus: "",
                associatedSong: nil)
        ]
        chu.rating = UserChunithmRatingList(
            best: [UserChunithmRatingListEntry(index: 0, musicId: 3001, score: 1_008_500, levelIndex: 3, associatedBestEntry: nil)],
            new: [UserChunithmRatingListEntry(index: 0, musicId: 3002, score: 1_007_000, levelIndex: 3, associatedBestEntry: nil)],
            candidate: [UserChunithmRatingListEntry(index: 0, musicId: 3001, score: 1_008_500, levelIndex: 3, associatedBestEntry: nil)]
        )
        chu.isNotEmpty = true

        let (preparedMai, preparedChu) = CFQNUser.prepare(
            maimai: mai, chunithm: chu, songs: songs, musics: musics, username: "alice")
        return (preparedMai, preparedChu, songs, musics)
    }

    private func jsonEncodableLegacyMaimai(_ maimai: CFQNUser.Maimai) -> CFQNUser.Maimai {
        var copy = maimai
        copy.custom.levelRecords.levels = copy.custom.levelRecords.levels.map { level in
            var updated = level
            updated.ratios = level.ratios.map { $0.isNaN ? 0.0 : $0 }
            return updated
        }
        return copy
    }

    private func allJSONKeys(in data: Data) throws -> Set<String> {
        let root = try JSONSerialization.jsonObject(with: data, options: [])
        var keys: Set<String> = []
        func walk(_ value: Any) {
            if let dict = value as? [String: Any] {
                for (k, v) in dict {
                    keys.insert(k)
                    walk(v)
                }
            } else if let array = value as? [Any] {
                for item in array {
                    walk(item)
                }
            }
        }
        walk(root)
        return keys
    }

    private func makeUser(songs: [MaimaiSongData], musics: [ChunithmMusicData]) -> CFQNUser {
        let user = CFQNUser()
        user.services = SlimTestServices()
        user.jwtToken = "tok-slim"
        user.username = "alice"
        user.cacheDefaults = cache
        user.cacheDirectory = cacheDirectory
        user.sharedDefaults = shared
        user.persistentDataLoader = { _ in
            let data = CFQPersistentData()
            data.maimai.songlist = songs
            data.chunithm.musics = musics
            return data
        }
        return user
    }

    // MARK: Tests

    func testEncodeCachesOmitsCustomAndAssociatedFieldsAndShrinksPayload() async throws {
        let (preparedMai, preparedChu, _, _) = makeFullPreparedPair()
        let fullMaiData = try JSONEncoder().encode(jsonEncodableLegacyMaimai(preparedMai))
        let fullChuData = try JSONEncoder().encode(preparedChu)

        let encoded = await CFQNUser.encodeCaches(
            username: "alice", generation: "", maimai: preparedMai, chunithm: preparedChu)
        let snapshot = try JSONDecoder().decode(CFQUserCache.Snapshot.self, from: XCTUnwrap(encoded))
        let slimMaiData = try JSONEncoder().encode(snapshot.maimai)
        let slimChuData = try JSONEncoder().encode(snapshot.chunithm)

        let maiKeys = try allJSONKeys(in: slimMaiData)
        let chuKeys = try allJSONKeys(in: slimChuData)

        XCTAssertFalse(maiKeys.contains("custom"), "maimai cache must omit custom")
        XCTAssertFalse(maiKeys.contains("associatedSong"), "maimai cache must omit associatedSong")
        XCTAssertFalse(chuKeys.contains("custom"), "chunithm cache must omit custom")
        XCTAssertFalse(chuKeys.contains("associatedSong"), "chunithm cache must omit associatedSong")
        XCTAssertFalse(chuKeys.contains("associatedBestEntry"), "chunithm cache must omit associatedBestEntry")

        XCTAssertLessThan(slimMaiData.count, fullMaiData.count)
        XCTAssertLessThan(slimChuData.count, fullChuData.count)

        // Direct decoding via CFQNUser.Maimai/Chunithm must keep working (e.g., SessionRefreshTests).
        let decodedMai = try JSONDecoder().decode(CFQNUser.Maimai.self, from: slimMaiData)
        let decodedChu = try JSONDecoder().decode(CFQNUser.Chunithm.self, from: slimChuData)
        XCTAssertEqual(decodedMai.nickname, preparedMai.nickname)
        XCTAssertEqual(decodedMai.recent.first?.players, ["P1"])
        XCTAssertEqual(decodedChu.nickname, preparedChu.nickname)
        XCTAssertEqual(decodedChu.rating.best.count, 1)
    }

    func testLoadFromCacheMigratesLegacyFullCacheAndPreservesPreparedValues() async throws {
        let (preparedMai, preparedChu, songs, musics) = makeFullPreparedPair()
        let legacyMaiData = try JSONEncoder().encode(jsonEncodableLegacyMaimai(preparedMai))
        let legacyChuData = try JSONEncoder().encode(preparedChu)

        cache.set(legacyMaiData, forKey: "MaimaiCache")
        cache.set(legacyChuData, forKey: "ChunithmCache")

        let user = makeUser(songs: songs, musics: musics)
        try await user.loadFromCache()

        XCTAssertEqual(user.maimai.custom.rawRating, preparedMai.custom.rawRating)
        XCTAssertEqual(user.maimai.best.first?.associatedSong?.title, "Past Song")
        XCTAssertEqual(user.maimai.recent.first?.associatedSong?.title, "New Song")

        XCTAssertEqual(user.chunithm.custom.b30, preparedChu.custom.b30)
        XCTAssertEqual(user.chunithm.custom.n20, preparedChu.custom.n20)
        XCTAssertEqual(user.chunithm.recent.first?.associatedSong?.title, "Chu New Song")
        XCTAssertEqual(user.chunithm.rating.best.first?.associatedBestEntry?.associatedSong?.title, "Chu Best Song")

        XCTAssertNil(cache.object(forKey: "MaimaiCache"))
        XCTAssertNil(cache.object(forKey: "ChunithmCache"))

        let snapshot = try JSONDecoder().decode(CFQUserCache.Snapshot.self, from: Data(contentsOf: user.scoreCacheFile))
        XCTAssertEqual(snapshot.username, "alice")
        let migratedMaiData = try JSONEncoder().encode(snapshot.maimai)
        let migratedChuData = try JSONEncoder().encode(snapshot.chunithm)
        let migratedMaiKeys = try allJSONKeys(in: migratedMaiData)
        let migratedChuKeys = try allJSONKeys(in: migratedChuData)
        XCTAssertFalse(migratedMaiKeys.contains("custom"))
        XCTAssertFalse(migratedMaiKeys.contains("associatedSong"))
        XCTAssertFalse(migratedChuKeys.contains("custom"))
        XCTAssertFalse(migratedChuKeys.contains("associatedSong"))
        XCTAssertFalse(migratedChuKeys.contains("associatedBestEntry"))
        XCTAssertLessThan(migratedMaiData.count, legacyMaiData.count)
        XCTAssertLessThan(migratedChuData.count, legacyChuData.count)
    }

    func testLoadFromCacheDoesNotRewriteAlreadySlimmedCache() async throws {
        let (preparedMai, preparedChu, songs, musics) = makeFullPreparedPair()
        let encodedResult = await CFQNUser.encodeCaches(
            username: "alice", generation: "", maimai: preparedMai, chunithm: preparedChu)
        let user = makeUser(songs: songs, musics: musics)
        let file = user.scoreCacheFile
        try CFQLocalJSON.write(XCTUnwrap(encodedResult), to: file)
        let date = Date(timeIntervalSince1970: 10_000)
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: file.path)

        try await user.loadFromCache()

        let attributes = try FileManager.default.attributesOfItem(atPath: file.path)
        XCTAssertEqual(attributes[.modificationDate] as? Date, date)
        XCTAssertEqual(user.maimai.custom.rawRating, preparedMai.custom.rawRating)
        XCTAssertEqual(user.chunithm.custom.b30, preparedChu.custom.b30)
        XCTAssertEqual(user.chunithm.custom.n20, preparedChu.custom.n20)
        XCTAssertEqual(user.maimai.recent.first?.associatedSong?.title, "New Song")
        XCTAssertEqual(user.chunithm.recent.first?.associatedSong?.title, "Chu New Song")
    }

    func testWidgetScoreEntriesRetainAssociatedSongWhenEncoded() throws {
        let (preparedMai, preparedChu, _, _) = makeFullPreparedPair()
        let maiRecent = try XCTUnwrap(preparedMai.recent.first)
        let chuRecent = try XCTUnwrap(preparedChu.recent.first)

        let maiData = try JSONEncoder().encode(maiRecent)
        let chuData = try JSONEncoder().encode(chuRecent)
        let decodedMai = try JSONDecoder().decode(UserMaimaiRecentScoreEntry.self, from: maiData)
        let decodedChu = try JSONDecoder().decode(UserChunithmRecentScoreEntry.self, from: chuData)

        XCTAssertEqual(decodedMai.associatedSong?.title, "New Song")
        XCTAssertEqual(decodedChu.associatedSong?.title, "Chu New Song")

        let controller = WidgetDataController(storeURL: URL(fileURLWithPath: "/dev/null"))
        let widgetData = WidgetData(
            username: "alice",
            isPremium: false,
            maiRecentOne: maiRecent,
            chuRecentOne: chuRecent
        )
        try controller.save(data: widgetData)
        shared.set("alice", forKey: "currentUser")

        let snapshot = UserInfoFetcher.loadSnapshot(defaults: shared, controller: controller)
        XCTAssertEqual(snapshot.maiRecentOne?.associatedSong?.title, "New Song")
        XCTAssertEqual(snapshot.chuRecentOne?.associatedSong?.title, "Chu New Song")
    }
}
