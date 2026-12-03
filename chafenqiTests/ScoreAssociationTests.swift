//
//  ScoreAssociationTests.swift
//  chafenqiTests
//

import XCTest
@testable import chafenqi

final class ScoreAssociationTests: XCTestCase {
    // MARK: Fixtures

    private func maiSong(_ id: Int, _ type: String, _ title: String) -> MaimaiSongData {
        MaimaiSongData(
            musicId: id, title: title, type: type, constants: [1, 2, 3, 4, 5], level: ["1", "2", "3", "4", "5"],
            charts: [], coverId: id,
            basicInfo: .init(title: title, artist: "", genre: "", bpm: 0, version: 0, isNew: false))
    }

    private func maiBest(_ id: Int, _ type: String, level: Int = 3, sentinel: MaimaiSongData? = nil) -> UserMaimaiBestScoreEntry {
        UserMaimaiBestScoreEntry(
            musicId: id, levelIndex: level, type: type, achievements: 99, dxScore: 0, judgeStatus: "",
            syncStatus: "", lastModified: 0, associatedSong: sentinel)
    }

    private func maiRecent(_ id: Int, _ type: String, ts: Int = 0, sentinel: MaimaiSongData? = nil) -> UserMaimaiRecentScoreEntry {
        UserMaimaiRecentScoreEntry(
            timestamp: ts, musicId: id, difficulty: "master", type: type, achievements: 99, newRecord: false,
            dxScore: 0, judgeStatus: "", syncStatus: "", noteTap: [], noteHold: [], noteSlide: [],
            noteTouch: [], noteBreak: [], maxCombo: "", maxSync: "", players: [], associatedSong: sentinel)
    }

    private func chuSong(_ id: Int, _ title: String) -> ChunithmMusicData {
        func chart() -> ChunithmMusicData.Charts.Chart { .init(enabled: true, constant: 1, level: "1", charter: nil) }
        return ChunithmMusicData(
            musicID: id, title: title, artist: "", genre: "", bpm: 0, from: "",
            charts: .init(
                basic: chart(), advanced: chart(), expert: chart(), master: chart(), ultima: chart(),
                worldsend: .init(enabled: false, constant: 0, level: "", charter: nil, wetype: nil, wediff: 0)))
    }

    private func chuBest(_ id: Int, level: Int = 3, score: Int = 990_000, sentinel: ChunithmMusicData? = nil) -> UserChunithmBestScoreEntry {
        UserChunithmBestScoreEntry(
            musicId: id, levelIndex: level, score: score, rankIndex: 0, clearStatus: "", judgeStatus: "",
            chainStatus: "", lastModified: 0, associatedSong: sentinel)
    }

    private func chuRecent(_ id: Int, diff: String = "master", sentinel: ChunithmMusicData? = nil) -> UserChunithmRecentScoreEntry {
        UserChunithmRecentScoreEntry(
            timestamp: 0, musicId: id, difficulty: diff, score: 990_000, newRecord: false,
            judgeCritical: 0, judgeJustice: 0, judgeAttack: 0, judgeMiss: 0,
            noteTap: "", noteHold: "", noteSlide: "", noteAir: "", noteFlick: "",
            rankIndex: 0, clearStatus: "", judgeStatus: "", chainStatus: "", associatedSong: sentinel)
    }

    private func rating(_ id: Int, level: Int, score: Int = 990_000) -> UserChunithmRatingListEntry {
        UserChunithmRatingListEntry(index: 0, musicId: id, score: score, levelIndex: level, associatedBestEntry: nil)
    }

    // MARK: Maimai

    func testMaimaiBestMatchesByIdAndType() {
        let songs = [maiSong(1, "std", "std1"), maiSong(1, "dx", "dx1"), maiSong(2, "dx", "dx2")]
        let r = CFQData.Maimai.assignAssociated(songs: songs, bests: [maiBest(1, "dx"), maiBest(1, "std"), maiBest(2, "dx")])
        XCTAssertEqual(r.map { $0.associatedSong?.title }, ["dx1", "std1", "dx2"])
    }

    func testMaimaiBestDuplicateKeepsFirst() {
        let songs = [maiSong(1, "dx", "first"), maiSong(1, "dx", "second")]
        let r = CFQData.Maimai.assignAssociated(songs: songs, bests: [maiBest(1, "dx")])
        XCTAssertEqual(r[0].associatedSong?.title, "first")
    }

    func testMaimaiBestMissingSetsNilEvenWithPreviousValue() {
        let old = maiSong(9, "dx", "old")
        let r = CFQData.Maimai.assignAssociated(songs: [maiSong(1, "dx", "a")], bests: [maiBest(9, "dx", sentinel: old), maiBest(1, "std", sentinel: old)])
        XCTAssertNil(r[0].associatedSong)
        XCTAssertNil(r[1].associatedSong)
    }

    func testMaimaiRecentMatchDuplicateAndMissing() {
        let old = maiSong(9, "dx", "old")
        let songs = [maiSong(1, "dx", "first"), maiSong(1, "dx", "second"), maiSong(2, "std", "s2")]
        let r = CFQData.Maimai.assignAssociated(songs: songs, recents: [maiRecent(1, "dx"), maiRecent(2, "std"), maiRecent(2, "dx", sentinel: old), maiRecent(3, "dx")])
        XCTAssertEqual(r[0].associatedSong?.title, "first")
        XCTAssertEqual(r[1].associatedSong?.title, "s2")
        XCTAssertNil(r[2].associatedSong)
        XCTAssertNil(r[3].associatedSong)
    }

    func testMaimaiEmptyInputs() {
        XCTAssertTrue(CFQData.Maimai.assignAssociated(songs: [], bests: []).isEmpty)
        XCTAssertNil(CFQData.Maimai.assignAssociated(songs: [], recents: [maiRecent(1, "dx")])[0].associatedSong)
    }

    // MARK: Chunithm best / recent

    func testChunithmBestDuplicateKeepsFirstAndMissingKeepsOriginal() {
        let orig = chuSong(999, "orig")
        let songs = [chuSong(1, "first"), chuSong(1, "second"), chuSong(2, "two")]
        let r = CFQData.Chunithm.assignAssociated(songs: songs, bests: [chuBest(1), chuBest(2), chuBest(5, sentinel: orig), chuBest(6)])
        XCTAssertEqual(r[0].associatedSong?.title, "first")
        XCTAssertEqual(r[1].associatedSong?.title, "two")
        XCTAssertEqual(r[2].associatedSong?.title, "orig")
        XCTAssertNil(r[3].associatedSong)
    }

    func testChunithmRecentNormalDuplicateAndMissing() {
        let orig = chuSong(999, "orig")
        let songs = [chuSong(1, "first"), chuSong(1, "second")]
        let r = CFQData.Chunithm.assignAssociated(songs: songs, recents: [chuRecent(1), chuRecent(7, sentinel: orig), chuRecent(8)])
        XCTAssertEqual(r[0].associatedSong?.title, "first")
        XCTAssertEqual(r[1].associatedSong?.title, "orig")
        XCTAssertNil(r[2].associatedSong)
    }

    func testChunithmRecentWorldsEndOnlyAssociatesIdsFrom8000() {
        let orig = chuSong(999, "orig")
        let songs = [chuSong(100, "low"), chuSong(8001, "we-first"), chuSong(8001, "we-second"), chuSong(8000, "edge")]
        let r = CFQData.Chunithm.assignAssociated(songs: songs, recents: [
            chuRecent(100, diff: "worldsend", sentinel: orig),  // < 8000 not associated, keeps original
            chuRecent(100, diff: "worldsend"),
            chuRecent(8001, diff: "worldsend"),
            chuRecent(8000, diff: "worldsend"),
            chuRecent(8002, diff: "worldsend"),
            chuRecent(100, diff: "master"),  // non-WE still associates a low id
            chuRecent(8001, diff: "master"),
        ])
        XCTAssertEqual(r[0].associatedSong?.title, "orig")
        XCTAssertNil(r[1].associatedSong)
        XCTAssertEqual(r[2].associatedSong?.title, "we-first")
        XCTAssertEqual(r[3].associatedSong?.title, "edge")
        XCTAssertNil(r[4].associatedSong)
        XCTAssertEqual(r[5].associatedSong?.title, "low")
        XCTAssertEqual(r[6].associatedSong?.title, "we-first")
    }

    // MARK: Chunithm rating

    func testChunithmRatingAssociatesAllThreeGroups() {
        let bests = [chuBest(1, level: 3, score: 1), chuBest(1, level: 3, score: 2), chuBest(1, level: 2, score: 3), chuBest(2, level: 3, score: 4)]
        let list = UserChunithmRatingList(
            best: [rating(1, level: 3), rating(1, level: 2)],
            new: [rating(2, level: 3)],
            candidate: [rating(1, level: 4), rating(2, level: 3)])
        let r = CFQData.Chunithm.assignAssociated(bests: bests, ratings: list)
        XCTAssertEqual(r.best[0].associatedBestEntry?.score, 1)  // duplicate keeps first
        XCTAssertEqual(r.best[1].associatedBestEntry?.score, 3)
        XCTAssertEqual(r.new[0].associatedBestEntry?.score, 4)
        XCTAssertNil(r.candidate[0].associatedBestEntry)  // missing
        XCTAssertEqual(r.candidate[1].associatedBestEntry?.score, 4)
    }

    func testChunithmRatingMissingKeepsOriginalBestEntry() {
        var e = rating(5, level: 0)
        e.associatedBestEntry = chuBest(5, level: 0, score: 77)
        let r = CFQData.Chunithm.assignAssociated(bests: [chuBest(1)], ratings: UserChunithmRatingList(best: [e], new: [], candidate: []))
        XCTAssertEqual(r.best[0].associatedBestEntry?.score, 77)
    }

    // MARK: Large sample

    func testLargeSampleChunithmPerformanceAndResult() {
        let songs = (0..<2000).map { chuSong($0, "s\($0)") }
        let bests = (0..<5000).map { chuBest($0 % 2200) }
        var result: UserChunithmBestScores = []
        measure { result = CFQData.Chunithm.assignAssociated(songs: songs, bests: bests) }
        XCTAssertEqual(result[10].associatedSong?.title, "s10")
        XCTAssertNil(result[2100].associatedSong)
    }

    func testLargeSampleMaimaiPerformanceAndResult() {
        let msongs = (0..<2000).map { maiSong($0, "dx", "m\($0)") }
        let mrecents = (0..<5000).map { maiRecent($0 % 2200, "dx") }
        var mres: UserMaimaiRecentScores = []
        measure { mres = CFQData.Maimai.assignAssociated(songs: msongs, recents: mrecents) }
        XCTAssertEqual(mres[10].associatedSong?.title, "m10")
        XCTAssertNil(mres[2100].associatedSong)
    }
}
