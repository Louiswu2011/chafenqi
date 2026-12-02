//
//  DayRecordsTests.swift
//  chafenqiTests
//

import XCTest
@testable import chafenqi

final class DayRecordsTests: XCTestCase {
    private func makeCalendar(_ id: String) -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: id)!
        return c
    }

    private func ts(_ c: Calendar, _ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ mi: Int = 0, _ s: Int = 0) -> Int {
        Int(c.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: mi, second: s))!.timeIntervalSince1970)
    }

    // MARK: Fixtures

    private func mai(_ t: Int) -> UserMaimaiRecentScoreEntry {
        UserMaimaiRecentScoreEntry(
            timestamp: t, musicId: t, difficulty: "master", type: "dx", achievements: 99, newRecord: false,
            dxScore: 0, judgeStatus: "", syncStatus: "", noteTap: [], noteHold: [], noteSlide: [],
            noteTouch: [], noteBreak: [], maxCombo: "", maxSync: "", players: [])
    }

    private func maiInfo(_ t: Int, rating: Int, pc: Int) -> UserMaimaiPlayerInfoEntry {
        UserMaimaiPlayerInfoEntry(
            timestamp: t, nickname: "", trophy: "", rating: rating, maxRating: rating, stars: 0,
            charUrl: "", gradeUrl: "", playCount: pc, stats: "")
    }

    private func chu(_ t: Int) -> UserChunithmRecentScoreEntry {
        UserChunithmRecentScoreEntry(
            timestamp: t, musicId: t, difficulty: "master", score: 990_000, newRecord: false,
            judgeCritical: 0, judgeJustice: 0, judgeAttack: 0, judgeMiss: 0,
            noteTap: "", noteHold: "", noteSlide: "", noteAir: "", noteFlick: "",
            rankIndex: 0, clearStatus: "", judgeStatus: "", chainStatus: "")
    }

    private func chuInfo(_ t: Int, rating: Double, pc: Int, op: Double = 0, gold: Int = 0) -> UserChunithmPlayerInfo {
        UserChunithmPlayerInfo(
            timestamp: t, nickname: "", level: "", trophy: "", plate: "", dan: 0, ribbon: 0, rating: rating,
            maxRating: rating, rawOverpower: op, percentOverpower: 0, lastPlayedDate: 0, friendCode: "",
            currentGold: 0, totalGold: gold, playCount: pc, charName: "", charUrl: "", charRank: "",
            charExp: 0, charIllust: "", ghostStatue: 0, silverStatue: 0, goldStatue: 0, rainbowStatue: 0)
    }

    // MARK: Maimai

    func testMaimaiEmptyInput() {
        let r = CFQMaimaiDayRecords(recents: [], deltas: [], calendar: makeCalendar("UTC"))
        XCTAssertEqual(r.dayPlayed, 0)
        XCTAssertTrue(r.records.isEmpty)
    }

    func testMaimaiMidnightBelongsOnlyToItsOwnDay() {
        let c = makeCalendar("UTC")
        let before = ts(c, 2024, 1, 9, 23, 59, 59), mid = ts(c, 2024, 1, 10), after = ts(c, 2024, 1, 10, 0, 0, 1)
        let r = CFQMaimaiDayRecords(recents: [mai(after), mai(mid), mai(before)], deltas: [], calendar: c)
        XCTAssertEqual(r.dayPlayed, 2)
        XCTAssertEqual(r.records.map { $0.recentEntries.count }, [1, 2])
        XCTAssertEqual(r.records[0].recentEntries.map(\.timestamp), [before])
        XCTAssertEqual(r.records[1].recentEntries.map(\.timestamp), [after, mid])  // keeps array order
        XCTAssertEqual(r.records[0].date, c.startOfDay(for: Date(timeIntervalSince1970: TimeInterval(before))))
        XCTAssertEqual(r.records[1].date, c.date(from: DateComponents(year: 2024, month: 1, day: 10)))
    }

    func testMaimaiDaylightSavingDay() {
        let c = makeCalendar("America/New_York")
        let a = ts(c, 2024, 3, 9, 23, 59, 59), b = ts(c, 2024, 3, 10, 0, 30), d = ts(c, 2024, 3, 10, 23, 30), e = ts(c, 2024, 3, 11)
        let r = CFQMaimaiDayRecords(recents: [mai(e), mai(d), mai(b), mai(a)], deltas: [], calendar: c)
        XCTAssertEqual(r.records.map { $0.recentEntries.count }, [1, 2, 1])
        XCTAssertEqual(r.records[1].date, c.date(from: DateComponents(year: 2024, month: 3, day: 10)))
        XCTAssertEqual(r.records[2].date, c.date(from: DateComponents(year: 2024, month: 3, day: 11)))
    }

    func testMaimaiLongGapDeltas() {
        let c = makeCalendar("UTC")
        let d1 = ts(c, 2023, 1, 5, 12), d2 = ts(c, 2024, 1, 5, 12)
        let r = CFQMaimaiDayRecords(
            recents: [mai(d2), mai(d1)],
            deltas: [maiInfo(d1, rating: 10000, pc: 100), maiInfo(d2, rating: 12000, pc: 150)], calendar: c)
        XCTAssertEqual(r.dayPlayed, 2)
        XCTAssertFalse(r.records[0].hasDelta)
        XCTAssertTrue(r.records[1].hasDelta)
        XCTAssertEqual(r.records[1].ratingDelta, 2000)
        XCTAssertEqual(r.records[1].pcDelta, 50)
        XCTAssertEqual(r.records[1].latestDelta?.timestamp, d2)
    }

    func testMaimaiMissingSnapshotDisablesNextDayDelta() {
        let c = makeCalendar("UTC")
        let d1 = ts(c, 2024, 1, 1, 12), d2 = ts(c, 2024, 1, 2, 12), d3 = ts(c, 2024, 1, 3, 12)
        let r = CFQMaimaiDayRecords(
            recents: [mai(d3), mai(d2), mai(d1)],
            deltas: [maiInfo(d1, rating: 100, pc: 1), maiInfo(d3, rating: 300, pc: 3)], calendar: c)
        XCTAssertEqual(r.records.map(\.hasDelta), [false, false, false])
        XCTAssertNil(r.records[1].latestDelta)
    }

    func testMaimaiLastSnapshotInArrayOrderWinsAndDeltaOnlyDaysAreIgnored() {
        let c = makeCalendar("UTC")
        let d1 = ts(c, 2024, 1, 1, 8), d1b = ts(c, 2024, 1, 1, 20), idle = ts(c, 2024, 1, 2, 12), d3 = ts(c, 2024, 1, 3, 12)
        let r = CFQMaimaiDayRecords(
            recents: [mai(d3), mai(d1b), mai(d1)],
            deltas: [maiInfo(d1, rating: 100, pc: 1), maiInfo(d1b, rating: 150, pc: 2), maiInfo(idle, rating: 999, pc: 99), maiInfo(d3, rating: 400, pc: 5)],
            calendar: c)
        XCTAssertEqual(r.dayPlayed, 2)
        XCTAssertEqual(r.records[0].latestDelta?.rating, 150)
        XCTAssertEqual(r.records[1].ratingDelta, 250)
        XCTAssertEqual(r.records[1].pcDelta, 3)
    }

    // MARK: Chunithm

    func testChunithmEmptyInput() {
        let r = CFQChunithmDayRecords(recents: [], deltas: [], calendar: makeCalendar("UTC"))
        XCTAssertEqual(r.dayPlayed, 0)
        XCTAssertTrue(r.records.isEmpty)
    }

    func testChunithmMidnightBelongsOnlyToItsOwnDay() {
        let c = makeCalendar("UTC")
        let before = ts(c, 2024, 1, 9, 23, 59, 59), mid = ts(c, 2024, 1, 10), after = ts(c, 2024, 1, 10, 0, 0, 1)
        let r = CFQChunithmDayRecords(recents: [chu(after), chu(mid), chu(before)], deltas: [], calendar: c)
        XCTAssertEqual(r.dayPlayed, 2)
        XCTAssertEqual(r.records.map { $0.recentEntries.count }, [1, 2])
        XCTAssertEqual(r.records[0].recentEntries.map(\.timestamp), [before])
        XCTAssertEqual(r.records[1].recentEntries.map(\.timestamp), [after, mid])
        XCTAssertEqual(r.records[1].date, c.date(from: DateComponents(year: 2024, month: 1, day: 10)))
    }

    func testChunithmDaylightSavingDay() {
        let c = makeCalendar("America/New_York")
        let a = ts(c, 2024, 3, 9, 23, 59, 59), b = ts(c, 2024, 3, 10, 0, 30), d = ts(c, 2024, 3, 10, 23, 30), e = ts(c, 2024, 3, 11)
        let r = CFQChunithmDayRecords(recents: [chu(e), chu(d), chu(b), chu(a)], deltas: [], calendar: c)
        XCTAssertEqual(r.records.map { $0.recentEntries.count }, [1, 2, 1])
        XCTAssertEqual(r.records[1].date, c.date(from: DateComponents(year: 2024, month: 3, day: 10)))
    }

    func testChunithmLongGapDeltas() {
        let c = makeCalendar("UTC")
        let d1 = ts(c, 2023, 1, 5, 12), d2 = ts(c, 2024, 1, 5, 12)
        let r = CFQChunithmDayRecords(
            recents: [chu(d2), chu(d1)],
            deltas: [chuInfo(d1, rating: 14.0, pc: 100, op: 1000, gold: 5000), chuInfo(d2, rating: 15.5, pc: 180, op: 2500, gold: 9000)],
            calendar: c)
        XCTAssertEqual(r.dayPlayed, 2)
        XCTAssertFalse(r.records[0].hasDelta)
        XCTAssertTrue(r.records[1].hasDelta)
        XCTAssertEqual(r.records[1].ratingDelta, 1.5, accuracy: 1e-9)
        XCTAssertEqual(r.records[1].pcDelta, 80)
        XCTAssertEqual(r.records[1].overpowerDelta, 1500, accuracy: 1e-9)
        XCTAssertEqual(r.records[1].totalGoldDelta, 4000)
    }

    func testChunithmMissingSnapshotDisablesNextDayDelta() {
        let c = makeCalendar("UTC")
        let d1 = ts(c, 2024, 1, 1, 12), d2 = ts(c, 2024, 1, 2, 12), d3 = ts(c, 2024, 1, 3, 12)
        let r = CFQChunithmDayRecords(
            recents: [chu(d3), chu(d2), chu(d1)],
            deltas: [chuInfo(d1, rating: 10, pc: 1), chuInfo(d3, rating: 12, pc: 3)], calendar: c)
        XCTAssertEqual(r.records.map(\.hasDelta), [false, false, false])
    }

    func testChunithmLastSnapshotInArrayOrderWins() {
        let c = makeCalendar("UTC")
        let d1 = ts(c, 2024, 1, 1, 8), d1b = ts(c, 2024, 1, 1, 20), d2 = ts(c, 2024, 1, 2, 12)
        let r = CFQChunithmDayRecords(
            recents: [chu(d2), chu(d1b), chu(d1)],
            deltas: [chuInfo(d1, rating: 10, pc: 1), chuInfo(d1b, rating: 11, pc: 2), chuInfo(d2, rating: 13, pc: 6)], calendar: c)
        XCTAssertEqual(r.records[0].latestDelta?.rating, 11)
        XCTAssertEqual(r.records[1].ratingDelta, 2, accuracy: 1e-9)
        XCTAssertEqual(r.records[1].pcDelta, 4)
    }
}
