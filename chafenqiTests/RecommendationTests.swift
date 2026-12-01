//
//  RecommendationTests.swift
//  chafenqiTests
//

import XCTest
@testable import chafenqi

final class RecommendationTests: XCTestCase {
    private func mai(_ ts: Int, ach: Double = 98.0, judge: String = "", sync: String = "", newRecord: Bool = false)
        -> UserMaimaiRecentScoreEntry
    {
        UserMaimaiRecentScoreEntry(
            timestamp: ts, musicId: ts, difficulty: "master", type: "dx", achievements: ach,
            newRecord: newRecord, dxScore: 0, judgeStatus: judge, syncStatus: sync,
            noteTap: [], noteHold: [], noteSlide: [], noteTouch: [], noteBreak: [],
            maxCombo: "", maxSync: "", players: [])
    }

    private func chu(_ ts: Int, score: Int = 990_000, judge: String = "", chain: String = "", newRecord: Bool = false)
        -> UserChunithmRecentScoreEntry
    {
        UserChunithmRecentScoreEntry(
            timestamp: ts, musicId: ts, difficulty: "master", score: score, newRecord: newRecord,
            judgeCritical: 0, judgeJustice: 0, judgeAttack: 0, judgeMiss: 0,
            noteTap: "", noteHold: "", noteSlide: "", noteAir: "", noteFlick: "",
            rankIndex: 0, clearStatus: "", judgeStatus: judge, chainStatus: chain)
    }

    func testMaimaiSingleApPlusDoesNotCrash() {
        let e = mai(1, judge: "applus")
        let r = CFQNUser.Maimai.Custom.recommendations(from: [e])
        XCTAssertEqual(r[e], "MAX")
        XCTAssertEqual(r.count, 1)
    }

    func testMaimaiApPlusApFcOnlyDoesNotCrash() {
        let a = mai(3, judge: "applus")
        let b = mai(2, judge: "ap")
        let c = mai(1, judge: "fc")
        let r = CFQNUser.Maimai.Custom.recommendations(from: [a, b, c])
        XCTAssertEqual(r[a], "MAX")
        XCTAssertEqual(r[b], "AP")
        XCTAssertEqual(r[c], "FC")
        XCTAssertEqual(r.count, 3)
    }

    func testMaimaiNormalScenarioHighScoreAndMostRecent() {
        let hs = mai(10, ach: 100.9)
        let ro = mai(30, ach: 90.0)
        let other = mai(20, ach: 95.0)
        let r = CFQNUser.Maimai.Custom.recommendations(from: [ro, other, hs])
        XCTAssertEqual(r[hs], "HS")
        XCTAssertEqual(r[ro], "RO")
        XCTAssertNil(r[other])
    }

    func testChunithmSingleMaxScoreDoesNotCrash() {
        let e = chu(1, score: 1_010_000)
        let r = CFQNUser.Chunithm.Custom.recommendations(from: [e])
        XCTAssertEqual(r[e], "MAX")
        XCTAssertEqual(r.count, 1)
    }

    func testChunithmMaxAjFcOnlyDoesNotCrash() {
        let a = chu(3, score: 1_010_000)
        let b = chu(2, judge: "alljustice")
        let c = chu(1, judge: "fullcombo")
        let r = CFQNUser.Chunithm.Custom.recommendations(from: [a, b, c])
        XCTAssertEqual(r[a], "MAX")
        XCTAssertEqual(r[b], "AJ")
        XCTAssertEqual(r[c], "FC")
        XCTAssertEqual(r.count, 3)
    }

    func testChunithmNormalScenario() {
        let hs = chu(10, score: 1_005_000)
        let ro = chu(30, score: 950_000)
        let other = chu(20, score: 980_000)
        let r = CFQNUser.Chunithm.Custom.recommendations(from: [ro, other, hs])
        XCTAssertEqual(r[hs], "HS")
        XCTAssertEqual(r[ro], "RO")
        XCTAssertNil(r[other])
    }
}
