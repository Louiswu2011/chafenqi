//
//  GameDataFetchTests.swift
//  chafenqiTests
//

import XCTest
import Testing
@testable import chafenqi

private struct StubMaimaiFetcher: MaimaiDataFetching {
    var recent: Result<UserMaimaiRecentScores, Error> = .success([])
    var extra: Result<UserMaimaiExtra, Error> = .success(.empty)

    func fetchUserInfo() async throws -> UserMaimaiPlayerInfos { [] }
    func fetchBestEntries() async throws -> UserMaimaiBestScores { [] }
    func fetchRecentEntries() async throws -> UserMaimaiRecentScores { try recent.get() }
    func fetchExtraEntry() async throws -> UserMaimaiExtra { try extra.get() }
}

private struct StubChunithmFetcher: ChunithmDataFetching {
    var recent: Result<UserChunithmRecentScores, Error> = .success([])

    func fetchUserInfo() async throws -> UserChunithmPlayerInfos { [] }
    func fetchBestEntries() async throws -> UserChunithmBestScores { [] }
    func fetchRecentEntries() async throws -> UserChunithmRecentScores { try recent.get() }
    func fetchRatingEntries() async throws -> UserChunithmRatingList { .empty }
    func fetchExtraEntries() async throws -> UserChunithmExtra { .empty }
}

final class GameDataFetchTests: XCTestCase {
    private func mai(_ ts: Int) -> UserMaimaiRecentScoreEntry {
        UserMaimaiRecentScoreEntry(
            timestamp: ts, musicId: ts, difficulty: "master", type: "dx", achievements: 98,
            newRecord: false, dxScore: 0, judgeStatus: "", syncStatus: "",
            noteTap: [], noteHold: [], noteSlide: [], noteTouch: [], noteBreak: [],
            maxCombo: "", maxSync: "", players: [])
    }

    private func chu(_ ts: Int) -> UserChunithmRecentScoreEntry {
        UserChunithmRecentScoreEntry(
            timestamp: ts, musicId: ts, difficulty: "master", score: 990_000, newRecord: false,
            judgeCritical: 0, judgeJustice: 0, judgeAttack: 0, judgeMiss: 0,
            noteTap: "", noteHold: "", noteSlide: "", noteAir: "", noteFlick: "",
            rankIndex: 0, clearStatus: "", judgeStatus: "", chainStatus: "")
    }

    func testMaimaiNetworkErrorPropagates() async {
        let fetcher = StubMaimaiFetcher(recent: .failure(URLError(.timedOut)))
        do {
            _ = try await CFQNUser.Maimai(fetcher: fetcher)
            XCTFail("expected init to throw")
        } catch {
            XCTAssertEqual((error as? URLError)?.code, .timedOut)
        }
    }

    func testMaimaiEntryNotFoundKeepsEmptyData() async throws {
        let fetcher = StubMaimaiFetcher(recent: .failure(CFQServerError.EntryNotFoundError))
        let data = try await CFQNUser.Maimai(fetcher: fetcher)
        XCTAssertFalse(data.isNotEmpty)
        XCTAssertTrue(data.recent.isEmpty)
    }

    func testMaimaiSuccessSortsRecentDescending() async throws {
        let fetcher = StubMaimaiFetcher(recent: .success([mai(1), mai(3), mai(2)]))
        let data = try await CFQNUser.Maimai(fetcher: fetcher)
        XCTAssertTrue(data.isNotEmpty)
        XCTAssertEqual(data.recent.map { $0.timestamp }, [3, 2, 1])
    }

    func testMaimaiExtraErrorIsSwallowed() async throws {
        let fetcher = StubMaimaiFetcher(
            recent: .success([mai(1)]), extra: .failure(URLError(.notConnectedToInternet)))
        let data = try await CFQNUser.Maimai(fetcher: fetcher)
        XCTAssertTrue(data.isNotEmpty)
    }

    func testChunithmNetworkErrorPropagates() async {
        let fetcher = StubChunithmFetcher(recent: .failure(URLError(.timedOut)))
        do {
            _ = try await CFQNUser.Chunithm(fetcher: fetcher)
            XCTFail("expected init to throw")
        } catch {
            XCTAssertEqual((error as? URLError)?.code, .timedOut)
        }
    }

    func testChunithmEntryNotFoundKeepsEmptyData() async throws {
        let fetcher = StubChunithmFetcher(recent: .failure(CFQServerError.EntryNotFoundError))
        let data = try await CFQNUser.Chunithm(fetcher: fetcher)
        XCTAssertFalse(data.isNotEmpty)
    }

    func testChunithmSuccessSortsRecentDescending() async throws {
        let fetcher = StubChunithmFetcher(recent: .success([chu(1), chu(3), chu(2)]))
        let data = try await CFQNUser.Chunithm(fetcher: fetcher)
        XCTAssertTrue(data.isNotEmpty)
        XCTAssertEqual(data.recent.map { $0.timestamp }, [3, 2, 1])
    }
}

struct MaimaiRecentDXScoreTests {
    private func recentRecord(
        type: String = "DX", achievements: Double = 98.5, dxScore: Int = 0
    ) -> [String: Any] {
        [
            "timestamp": 123, "musicId": 456, "difficulty": "master", "type": type,
            "achievements": achievements, "newRecord": false, "dxScore": dxScore,
            "judgeStatus": "", "syncStatus": "", "maxCombo": "", "maxSync": "", "players": [String](),
            "noteTap": ["10", "2", "3", "4", "5"],
            "noteHold": ["1", "0", "0", "0", "0"],
            "noteSlide": ["0", "4", "0", "0", "0"],
            "noteTouch": ["0", "0", "5", "0", "0"],
            "noteBreak": ["2", "1", "1", "10", "10"]
        ]
    }

    private func serverScore(_ record: [String: Any]) throws -> Int {
        let data = try JSONSerialization.data(withJSONObject: [record])
        let scores = try CFQServer.decoder.decode(UserMaimaiRecentScores.self, from: data)
        return try #require(scores.first).dxScore
    }

    private func cachedScore(_ record: [String: Any]) throws -> Int {
        let data = try JSONSerialization.data(withJSONObject: [
            "nickname": "", "info": [], "best": [], "recent": [record], "isNotEmpty": true,
            "extra": ["avatars": [], "characters": [], "frames": [], "nameplates": [], "partners": [], "trophies": []]
        ])
        let cache = try JSONDecoder().decode(CFQUserCache.MaimaiCachePayload.self, from: data)
        return try #require(cache.toMaimai().recent.first).dxScore
    }

    @Test func calculatesDXScoreUsingAllFiveNoteTypes() throws {
        let record = recentRecord()
        #expect(try serverScore(record) == 62)
        #expect(try cachedScore(record) == 62)
    }

    @Test func acceptsJudgmentsWithLeadingNoteLabels() throws {
        var record = recentRecord()
        record["noteTap"] = ["TAP", " 10 ", "2", "3", "4", "5"]
        record["noteHold"] = ["HOLD", "1", "0", "0", "0", "0"]
        record["noteSlide"] = ["SLIDE", "0", "4", "0", "0", "0"]
        record["noteTouch"] = ["TOUCH", "0", "0", "5", "0", "0"]
        record["noteBreak"] = ["BREAK", "2", "1", "1", "10", "10"]
        #expect(try serverScore(record) == 62)
        #expect(try cachedScore(record) == 62)
    }

    @Test(arguments: [
        ["-", "-", "-", "-", "-"], ["―", "—", "―", "—", "―"], ["", " ", "\t", "", ""], [""], []
    ])
    func calculatesStandardChartWithNoTouchNotes(touch: [String]) throws {
        var record = recentRecord(type: "SD")
        record["noteTouch"] = touch
        #expect(try serverScore(record) == 57)
        #expect(try cachedScore(record) == 57)
    }

    @Test func requiresTouchJudgmentsForDeluxeChart() throws {
        var record = recentRecord()
        record["noteTouch"] = [String]()
        #expect(try serverScore(record) == 0)
        #expect(try cachedScore(record) == 0)
    }

    @Test func keepsExistingScore() throws {
        let record = recentRecord(dxScore: 321)
        #expect(try serverScore(record) == 321)
        #expect(try cachedScore(record) == 321)
    }

    @Test func requiresPositiveAchievements() throws {
        let record = recentRecord(achievements: 0)
        #expect(try serverScore(record) == 0)
        #expect(try cachedScore(record) == 0)
    }

    @Test(arguments: [
        [], ["1", "2", "3"], ["10", "2", "3", "", "5"], ["10", "2", "3", "4", "n/a"],
        ["10", "2", "3", "4", "-1"], ["BAD", "10", "2", "3", "4", "5"],
        [String(Int.max), "0", "0", "0", "0"], ["0", "0", String(Int.max), "0", "0"]
    ])
    func rejectsIncompleteInvalidOrOverflowingJudgments(tap: [String]) throws {
        var record = recentRecord()
        record["noteTap"] = tap
        #expect(try serverScore(record) == 0)
        #expect(try cachedScore(record) == 0)
    }

    @Test func keepsGenuineZeroScore() throws {
        var record = recentRecord(achievements: 45)
        for key in ["noteTap", "noteHold", "noteSlide", "noteTouch", "noteBreak"] {
            record[key] = ["0", "0", "0", "3", "5"]
        }
        #expect(try serverScore(record) == 0)
        #expect(try cachedScore(record) == 0)
    }
}
