//
//  GameDataFetchTests.swift
//  chafenqiTests
//

import XCTest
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
