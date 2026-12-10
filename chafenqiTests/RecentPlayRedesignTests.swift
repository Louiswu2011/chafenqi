//
//  RecentPlayRedesignTests.swift
//  chafenqiTests
//

import XCTest
import SwiftUI
@testable import chafenqi

final class RecentPlayRedesignTests: XCTestCase {

    // MARK: - Helpers

    private var fixedCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
        return calendar
    }

    private func makeDate(year: Int, month: Int, day: Int, hour: Int = 14, minute: Int = 22) -> Date {
        let components = DateComponents(
            timeZone: fixedCalendar.timeZone,
            year: year,
            month: month,
            day: day,
            hour: hour,
            minute: minute
        )
        return fixedCalendar.date(from: components)!
    }

    private func makeMaiSong(
        musicId: Int = 101,
        title: String = "Test Song",
        artist: String = "Test Artist",
        type: String = "DX",
        constants: [Double] = [4.0, 7.5, 11.8, 13.8, 14.5],
        level: [String] = ["4", "7+", "11+", "13+", "14+"],
        charts: [MaimaiSongData.MaimaiSongChartData] = []
    ) -> MaimaiSongData {
        let info = MaimaiSongData.MaimaiSongBasicInfo(
            title: title,
            artist: artist,
            genre: "POPS",
            bpm: 180,
            version: 24000,
            isNew: false
        )
        return MaimaiSongData(
            musicId: musicId,
            title: title,
            type: type,
            constants: constants,
            level: level,
            charts: charts,
            coverId: musicId,
            basicInfo: info
        )
    }

    private func makeMaiEntry(
        timestamp: Int = 1_764_742_920,
        musicId: Int = 101,
        difficulty: String = "Master",
        type: String = "DX",
        achievements: Double = 100.8421,
        newRecord: Bool = false,
        dxScore: Int = 2890,
        judgeStatus: String = "",
        syncStatus: String = "",
        noteTap: [String] = ["100", "5", "1", "0", "0"],
        noteHold: [String] = ["20", "1", "0", "0", "0"],
        noteSlide: [String] = ["30", "2", "0", "0", "0"],
        noteTouch: [String] = ["10", "0", "0", "0", "0"],
        noteBreak: [String] = ["5", "1", "0", "0", "0"],
        maxCombo: String = "200/200",
        maxSync: String = "200/200",
        players: [String] = ["―"],
        associatedSong: MaimaiSongData? = nil
    ) -> UserMaimaiRecentScoreEntry {
        UserMaimaiRecentScoreEntry(
            timestamp: timestamp,
            musicId: musicId,
            difficulty: difficulty,
            type: type,
            achievements: achievements,
            newRecord: newRecord,
            dxScore: dxScore,
            judgeStatus: judgeStatus,
            syncStatus: syncStatus,
            noteTap: noteTap,
            noteHold: noteHold,
            noteSlide: noteSlide,
            noteTouch: noteTouch,
            noteBreak: noteBreak,
            maxCombo: maxCombo,
            maxSync: maxSync,
            players: players,
            associatedSong: associatedSong
        )
    }

    private func makeChuSong(
        musicId: Int = 8001,
        title: String = "Chu Song",
        artist: String = "Chu Artist",
        masterConstant: Double = 14.3,
        ultimaConstant: Double = 14.9
    ) -> ChunithmMusicData {
        let chart0 = ChunithmMusicData.Charts.Chart(enabled: true, constant: 4.0, level: "4", charter: "A")
        let chart1 = ChunithmMusicData.Charts.Chart(enabled: true, constant: 8.5, level: "8+", charter: "B")
        let chart2 = ChunithmMusicData.Charts.Chart(enabled: true, constant: 12.2, level: "12", charter: "C")
        let chart3 = ChunithmMusicData.Charts.Chart(enabled: true, constant: masterConstant, level: "14", charter: "D")
        let chart4 = ChunithmMusicData.Charts.Chart(enabled: ultimaConstant > 0, constant: ultimaConstant, level: "14+", charter: "E")
        let weChart = ChunithmMusicData.Charts.WEChart(enabled: false, constant: 0.0, level: "", charter: nil, wetype: nil, wediff: 0)
        let charts = ChunithmMusicData.Charts(
            basic: chart0, advanced: chart1, expert: chart2, master: chart3, ultima: chart4, worldsend: weChart
        )
        return ChunithmMusicData(
            musicID: musicId,
            title: title,
            artist: artist,
            genre: "ORIGINAL",
            bpm: 200,
            from: "NEW",
            charts: charts
        )
    }

    private func makeChuEntry(
        timestamp: Int = 1_764_742_920,
        musicId: Int = 8001,
        difficulty: String = "Master",
        score: Int = 1_008_450,
        newRecord: Bool = false,
        judgeCritical: Int = 990,
        judgeJustice: Int = 8,
        judgeAttack: Int = 2,
        judgeMiss: Int = 0,
        noteTap: String = "99.80%",
        noteHold: String = "100.00%",
        noteSlide: String = "98.50%",
        noteAir: String = "100.00%",
        noteFlick: String = "99.00%",
        rankIndex: Int = 12,
        clearStatus: String = "clear",
        judgeStatus: String = "",
        chainStatus: String = "",
        associatedSong: ChunithmMusicData? = nil
    ) -> UserChunithmRecentScoreEntry {
        UserChunithmRecentScoreEntry(
            timestamp: timestamp,
            musicId: musicId,
            difficulty: difficulty,
            score: score,
            newRecord: newRecord,
            judgeCritical: judgeCritical,
            judgeJustice: judgeJustice,
            judgeAttack: judgeAttack,
            judgeMiss: judgeMiss,
            noteTap: noteTap,
            noteHold: noteHold,
            noteSlide: noteSlide,
            noteAir: noteAir,
            noteFlick: noteFlick,
            rankIndex: rankIndex,
            clearStatus: clearStatus,
            judgeStatus: judgeStatus,
            chainStatus: chainStatus,
            associatedSong: associatedSong
        )
    }

    // MARK: - 1. Filter & Duplicate DX Detection

    func testRecentPlayFilterStateAndConditions() {
        var filter = RecentPlayFilter()
        XCTAssertFalse(filter.isActive)
        XCTAssertFalse(filter.hasAnyCondition)

        // Search query alone affects hasAnyCondition, NOT isActive.
        filter.query = "  lumina  "
        XCTAssertFalse(filter.isActive)
        XCTAssertTrue(filter.hasAnyCondition)

        filter.query = "   \n "
        XCTAssertFalse(filter.hasAnyCondition)

        filter.onlyNewRecord = true
        XCTAssertTrue(filter.isActive)
        XCTAssertTrue(filter.hasAnyCondition)

        filter = RecentPlayFilter(onlyFullComboOrBetter: true)
        XCTAssertTrue(filter.isActive)

        filter = RecentPlayFilter(difficultyLevelIndex: 3)
        XCTAssertTrue(filter.isActive)
    }

    func testMaimaiDuplicateDXDetectionFixesFalsePositiveOnStandardCharts() {
        let dxSong = makeMaiSong(musicId: 10101, title: "Shared Title", type: "DX")
        let sdSong = makeMaiSong(musicId: 101, title: "Shared Title", type: "SD")
        let uniqueDx = makeMaiSong(musicId: 10202, title: "Unique DX", type: "DX")
        let songList = [dxSong, sdSong, uniqueDx]

        let dxEntry = makeMaiEntry(musicId: 10101, type: "DX", associatedSong: dxSong)
        let sdEntry = makeMaiEntry(musicId: 101, type: "SD", associatedSong: sdSong)
        let uniqueDxEntry = makeMaiEntry(musicId: 10202, type: "DX", associatedSong: uniqueDx)
        let unassociatedSdEntry = makeMaiEntry(musicId: 101, type: "SD", associatedSong: nil)

        XCTAssertTrue(RecentPlayLogic.isMaimaiDuplicateDX(entry: dxEntry, songList: songList))
        XCTAssertFalse(RecentPlayLogic.isMaimaiDuplicateDX(entry: sdEntry, songList: songList))
        XCTAssertFalse(RecentPlayLogic.isMaimaiDuplicateDX(entry: uniqueDxEntry, songList: songList))
        XCTAssertFalse(RecentPlayLogic.isMaimaiDuplicateDX(entry: unassociatedSdEntry, songList: songList))
    }

    // MARK: - 2. Natural Day Grouping, Row Metadata, Filtering & Pagination

    func testSessionDayTitleAndTimeOnlyFormatting() {
        let now = makeDate(year: 2026, month: 12, day: 6, hour: 18, minute: 0)
        let todayDate = makeDate(year: 2026, month: 12, day: 6, hour: 9, minute: 5)
        let yesterdayDate = makeDate(year: 2026, month: 12, day: 5, hour: 21, minute: 45)
        let sameYearDate = makeDate(year: 2026, month: 10, day: 3, hour: 15, minute: 12)
        let crossYearDate = makeDate(year: 2025, month: 12, day: 3, hour: 11, minute: 30)

        XCTAssertEqual(RecentPlayLogic.sessionDayTitle(for: todayDate, now: now, calendar: fixedCalendar), "今天")
        XCTAssertEqual(RecentPlayLogic.sessionDayTitle(for: yesterdayDate, now: now, calendar: fixedCalendar), "昨天")
        XCTAssertEqual(RecentPlayLogic.sessionDayTitle(for: sameYearDate, now: now, calendar: fixedCalendar), "10 月 3 日")
        XCTAssertEqual(RecentPlayLogic.sessionDayTitle(for: crossYearDate, now: now, calendar: fixedCalendar), "2025 年 12 月 3 日")

        let ts = Int(todayDate.timeIntervalSince1970)
        XCTAssertEqual(RecentPlayLogic.timeOnlyText(from: ts, calendar: fixedCalendar), "09:05")
        XCTAssertEqual(RecentPlayLogic.timeOnlyText(from: 0, calendar: fixedCalendar), "")
    }

    func testBuildMaimaiSectionsPaginationFilterAndUniqueRowIDs() {
        let now = makeDate(year: 2026, month: 12, day: 6, hour: 22, minute: 0)
        let todayTs1 = Int(makeDate(year: 2026, month: 12, day: 6, hour: 14, minute: 22).timeIntervalSince1970)
        let todayTs2 = Int(makeDate(year: 2026, month: 12, day: 6, hour: 14, minute: 10).timeIntervalSince1970)
        let yesterdayTs1 = Int(makeDate(year: 2026, month: 12, day: 5, hour: 19, minute: 30).timeIntervalSince1970)
        let yesterdayTs2 = Int(makeDate(year: 2026, month: 12, day: 5, hour: 19, minute: 15).timeIntervalSince1970)

        let songA = makeMaiSong(musicId: 101, title: "Daybreak Signal", artist: "Lumina", type: "DX", constants: [4.0, 7.5, 11.8, 13.8, 14.5])
        let songB = makeMaiSong(musicId: 102, title: "Night Express", artist: "Sora", type: "SD", constants: [3.0, 7.0, 12.6, 13.5, 0.0])

        let entries = [
            makeMaiEntry(timestamp: todayTs1, musicId: 101, difficulty: "Master", type: "DX", achievements: 100.8421, newRecord: true, judgeStatus: "ap", syncStatus: "fdx", associatedSong: songA),
            // Duplicate timestamp & musicId & levelIndex should still yield distinct row IDs.
            makeMaiEntry(timestamp: todayTs1, musicId: 101, difficulty: "Re:Master", type: "DX", achievements: 99.7150, newRecord: false, judgeStatus: "", syncStatus: "fs", associatedSong: songA),
            makeMaiEntry(timestamp: todayTs2, musicId: 102, difficulty: "Expert", type: "SD", achievements: 100.2900, newRecord: false, judgeStatus: "fcplus", syncStatus: "", associatedSong: songB),
            makeMaiEntry(timestamp: yesterdayTs1, musicId: 101, difficulty: "Master", type: "DX", achievements: 100.1000, newRecord: true, judgeStatus: "fc", syncStatus: "", associatedSong: songA),
            makeMaiEntry(timestamp: yesterdayTs2, musicId: 102, difficulty: "Master", type: "SD", achievements: 98.5000, newRecord: false, judgeStatus: "", syncStatus: "", associatedSong: songB)
        ]

        // 1. Pagination cap at 4 items should keep yesterday's totalCountInDay == 2 even when only 1 item is visible.
        let paged = RecentPlayLogic.buildSections(
            entries: entries,
            songList: [songA, songB],
            filter: RecentPlayFilter(),
            visibleLimit: 4,
            now: now,
            calendar: fixedCalendar
        )
        XCTAssertEqual(paged.totalFilteredCount, 5)
        XCTAssertTrue(paged.hasMore)
        XCTAssertEqual(paged.sections.count, 2)
        XCTAssertEqual(paged.sections[0].headerText, "今天 · 3 首")
        XCTAssertEqual(paged.sections[0].items.count, 3)
        XCTAssertEqual(paged.sections[1].headerText, "昨天 · 2 首")
        XCTAssertEqual(paged.sections[1].items.count, 1)

        // Unique IDs across all items
        let allIds = paged.sections.flatMap(\.items).map(\.id)
        XCTAssertEqual(Set(allIds).count, allIds.count)

        // Badge & difficulty text assertions
        let firstItem = paged.sections[0].items[0]
        XCTAssertEqual(firstItem.difficultyBadgeText, "MAS 13.8")
        XCTAssertTrue(firstItem.isNewRecord)
        XCTAssertEqual(firstItem.gradeText, "SSS+")
        XCTAssertEqual(firstItem.statusBadgeText, "AP")

        let secondItem = paged.sections[0].items[1]
        XCTAssertEqual(secondItem.difficultyBadgeText, "Re:M 14.5")
        XCTAssertEqual(secondItem.statusBadgeText, "FS")

        // 2. Search by artist (case-insensitive with whitespace) + onlyFullComboOrBetter
        let filtered = RecentPlayLogic.buildSections(
            entries: entries,
            songList: [songA, songB],
            filter: RecentPlayFilter(query: "  sOrA ", onlyFullComboOrBetter: true),
            visibleLimit: 30,
            now: now,
            calendar: fixedCalendar
        )
        XCTAssertEqual(filtered.totalFilteredCount, 1)
        XCTAssertFalse(filtered.hasMore)
        XCTAssertEqual(filtered.sections.first?.items.first?.difficultyBadgeText, "EXP 12.6")
        XCTAssertEqual(filtered.sections.first?.items.first?.statusBadgeText, "FC+")

        // 3. Filter by onlyNewRecord + difficultyLevelIndex
        let nrMaster = RecentPlayLogic.buildSections(
            entries: entries,
            songList: [songA, songB],
            filter: RecentPlayFilter(onlyNewRecord: true, difficultyLevelIndex: 3),
            visibleLimit: 30,
            now: now,
            calendar: fixedCalendar
        )
        XCTAssertEqual(nrMaster.totalFilteredCount, 2)
        XCTAssertEqual(nrMaster.sections.count, 2)
    }

    func testBuildChunithmSectionsFilteringAndBadges() {
        let now = makeDate(year: 2026, month: 12, day: 6, hour: 20, minute: 0)
        let todayTs = Int(makeDate(year: 2026, month: 12, day: 6, hour: 16, minute: 5).timeIntervalSince1970)
        let song = makeChuSong(musicId: 8001, title: "Sky Horizon", artist: "Aoi", masterConstant: 14.3, ultimaConstant: 14.9)

        let entries = [
            makeChuEntry(timestamp: todayTs, musicId: 8001, difficulty: "Ultima", score: 1_009_200, newRecord: true, judgeStatus: "alljustice", chainStatus: "", associatedSong: song),
            makeChuEntry(timestamp: todayTs - 60, musicId: 8001, difficulty: "Master", score: 1_006_000, newRecord: false, judgeStatus: "", chainStatus: "fullchain", associatedSong: song)
        ]

        let all = RecentPlayLogic.buildSections(
            entries: entries,
            filter: RecentPlayFilter(),
            visibleLimit: 30,
            now: now,
            calendar: fixedCalendar
        )
        XCTAssertEqual(all.totalFilteredCount, 2)
        XCTAssertEqual(all.sections[0].items[0].difficultyBadgeText, "ULT 14.9")
        XCTAssertEqual(all.sections[0].items[0].gradeText, "SSS+")
        XCTAssertEqual(all.sections[0].items[0].statusBadgeText, "AJ")
        XCTAssertEqual(all.sections[0].items[1].statusBadgeText, "F.CHAIN")

        // Full chain alone does NOT satisfy onlyFullComboOrBetter (must be FC / AJ / AJC).
        let fcOnly = RecentPlayLogic.buildSections(
            entries: entries,
            filter: RecentPlayFilter(onlyFullComboOrBetter: true),
            visibleLimit: 30,
            now: now,
            calendar: fixedCalendar
        )
        XCTAssertEqual(fcOnly.totalFilteredCount, 1)
        XCTAssertEqual(fcOnly.sections[0].items[0].scoreText, "1,009,200")
    }

    // MARK: - 3. Maimai Judge Summary & Loss Estimation

    func testMaimaiJudgeSummaryTouchVisibilityAndShortArraySafety() {
        let stdEmptyTouch = makeMaiEntry(
            type: "SD",
            noteTap: ["100", "2"], // deliberately short (< 5) to verify bounds safety
            noteHold: ["10", "0", "0", "0", "0"],
            noteSlide: ["20", "0", "0", "0", "0"],
            noteTouch: ["", "-", " ", "-", ""],
            noteBreak: ["5", "0", "0", "0", "0"]
        )
        let stdSummary = MaimaiRecentJudgeSummary(entry: stdEmptyTouch, chart: nil)
        XCTAssertEqual(stdSummary.rows.map(\.kind), [.tap, .hold, .slide, .brk])
        XCTAssertEqual(stdSummary.rows[0].cells.count, 5)
        XCTAssertEqual(stdSummary.rows[0].cells[0].displayCount, "100")
        XCTAssertEqual(stdSummary.rows[0].cells[2].displayCount, "-")
        XCTAssertTrue(stdSummary.rows[0].cells[2].isZeroOrEmpty)
        XCTAssertFalse(stdSummary.hasAnyLossData)

        let stdWithTouchValues = makeMaiEntry(
            type: "SD",
            noteTouch: ["12", "0", "0", "0", "0"]
        )
        let stdWithTouchSummary = MaimaiRecentJudgeSummary(entry: stdWithTouchValues, chart: nil)
        XCTAssertEqual(stdWithTouchSummary.rows.map(\.kind), [.tap, .hold, .slide, .touch, .brk])

        let dxEmptyTouch = makeMaiEntry(
            type: "DX",
            noteTouch: ["-", "-", "-", "-", "-"]
        )
        let dxSummary = MaimaiRecentJudgeSummary(entry: dxEmptyTouch, chart: nil)
        XCTAssertEqual(dxSummary.rows.map(\.kind), [.tap, .hold, .slide, .touch, .brk])
    }

    func testMaimaiJudgeLossCalculationsAndZeroDivisionSafety() {
        // notes: tap=100, hold=20 (40w), slide=10 (30w), touch=10 (10w), break=4 (20w) => rawWeight = 200
        // nor = 100 / 200 = 0.5; br = 1 / 4 = 0.25
        let chart = MaimaiSongData.MaimaiSongChartData(notes: [100, 20, 10, 10, 4], charter: "Tester")
        let entry = makeMaiEntry(
            type: "DX",
            dxScore: 420,
            noteTap: ["90", "7", "2", "1", "0"],     // Great: 2*0.5*0.2 = 0.20%; Good: 1*0.5*0.5 = 0.25%
            noteHold: ["19", "0", "0", "0", "1"],    // Miss: 1*0.5*2.0 = 1.00%
            noteSlide: ["9", "0", "1", "0", "0"],    // Great: 1*0.5*0.6 = 0.30%
            noteTouch: ["10", "0", "0", "0", "0"],   // All 0 loss
            noteBreak: ["1", "1", "1", "1", "0"],    // Perf: ~-0.06% (0.0625); Great: ~-0.65% (0.15+0.5); Good: -1.68% (0.175+1.5)
            maxCombo: "143/144"
        )

        let summary = MaimaiRecentJudgeSummary(entry: entry, chart: chart)
        XCTAssertTrue(summary.hasAnyLossData)

        let tapCells = summary.rows[0].cells
        XCTAssertNil(tapCells[0].lossText) // C.PERF has no loss
        XCTAssertNil(tapCells[1].lossText) // Tap PERF has no loss
        XCTAssertEqual(tapCells[2].lossText, "-0.20%")
        XCTAssertEqual(tapCells[3].lossText, "-0.25%")
        XCTAssertNil(tapCells[4].lossText) // count == 0

        let holdCells = summary.rows[1].cells
        XCTAssertEqual(holdCells[4].lossText, "-1.00%")

        let slideCells = summary.rows[2].cells
        XCTAssertEqual(slideCells[2].lossText, "-0.30%")

        let breakCells = summary.rows[4].cells
        XCTAssertEqual(breakCells[1].lossText, "~-0.06%")
        XCTAssertEqual(breakCells[2].lossText, "~-0.65%")
        XCTAssertEqual(breakCells[3].lossText, "-1.68%")
        XCTAssertNil(breakCells[4].lossText)

        XCTAssertEqual(summary.maxCombo.current, 143)
        XCTAssertEqual(summary.maxCombo.total, 144)
        XCTAssertFalse(summary.maxCombo.isFullCombo)
        XCTAssertEqual(summary.maxCombo.displayText, "143 / 144")

        // DX Score max = (100+20+10+10+4)*3 = 432; 420/432 = 0.9722 -> 5 stars
        XCTAssertEqual(summary.dxScoreSummary?.maxScore, 432)
        XCTAssertEqual(summary.dxScoreSummary?.stars, 5)

        // Zero-note or missing-break safety
        let zeroChart = MaimaiSongData.MaimaiSongChartData(notes: [0, 0, 0, 0, 0], charter: "")
        let zeroSummary = MaimaiRecentJudgeSummary(entry: entry, chart: zeroChart)
        XCTAssertFalse(zeroSummary.hasAnyLossData)
        XCTAssertNil(zeroSummary.dxScoreSummary)

        let noBreakChart = MaimaiSongData.MaimaiSongChartData(notes: [100, 0, 0, 0, 0], charter: "")
        let noBreakSummary = MaimaiRecentJudgeSummary(entry: entry, chart: noBreakChart)
        XCTAssertNil(noBreakSummary.rows[4].cells[1].lossText)
    }

    func testMaimaiMaxComboParsingVariants() {
        let fc = MaimaiMaxComboInfo(raw: "684/684")
        XCTAssertTrue(fc.isFullCombo)
        XCTAssertEqual(fc.displayText, "684 / 684")

        let spaced = MaimaiMaxComboInfo(raw: " 680 / 684 ")
        XCTAssertFalse(spaced.isFullCombo)
        XCTAssertEqual(spaced.displayText, "680 / 684")

        let dash = MaimaiMaxComboInfo(raw: "―")
        XCTAssertFalse(dash.isFullCombo)
        XCTAssertEqual(dash.displayText, "-")
    }

    // MARK: - 4. Maimai Sync & Companion Summary

    func testMaimaiSyncCompanionFilteringAndEmptyState() {
        // Empty / placeholder players & invalid maxSync -> nil (card hidden)
        let soloEmpty = makeMaiEntry(maxSync: "0 / 0", players: [])
        XCTAssertNil(MaimaiSyncCompanionSummary(entry: soloEmpty))

        let soloPlaceholders = makeMaiEntry(maxSync: "―", players: ["―", "-", " ", "—"])
        XCTAssertNil(MaimaiSyncCompanionSummary(entry: soloPlaceholders))

        // Valid players with mixed placeholders
        let multi = makeMaiEntry(maxSync: "684/684", players: ["Kana", "―", " Sora "])
        let summary = MaimaiSyncCompanionSummary(entry: multi)
        XCTAssertEqual(summary?.players, ["Kana", "Sora"])
        XCTAssertEqual(summary?.maxSyncText, "684 / 684")

        // Players empty but valid maxSync -> still builds
        let syncOnly = makeMaiEntry(maxSync: "312 / 684", players: [])
        let syncOnlySummary = MaimaiSyncCompanionSummary(entry: syncOnly)
        XCTAssertEqual(syncOnlySummary?.players, [])
        XCTAssertEqual(syncOnlySummary?.maxSyncText, "312 / 684")
    }

    // MARK: - 5. Chunithm Judge Summary

    func testChunithmJudgeSummarySegmentsLossAndNoteAccuracy() {
        // total = 1000 => unit = 10.0; J loss = 10, A loss = 510, M loss = 1010
        let entry = makeChuEntry(
            judgeCritical: 985,
            judgeJustice: 10,
            judgeAttack: 4,
            judgeMiss: 1,
            noteTap: " 99.85% ",
            noteHold: "",
            noteSlide: "98.00%",
            noteAir: "   ",
            noteFlick: "100.00%"
        )

        let summary = ChunithmRecentJudgeSummary(entry: entry)
        XCTAssertEqual(summary.totalNotes, 1000)
        XCTAssertEqual(summary.segments.count, 4)

        XCTAssertEqual(summary.segments[0].count, 985)
        XCTAssertEqual(summary.segments[0].ratio, 0.985, accuracy: 0.0001)
        XCTAssertNil(summary.segments[0].lossPoints)
        XCTAssertNil(summary.segments[0].lossText)

        XCTAssertEqual(summary.segments[1].lossPoints, 100)
        XCTAssertEqual(summary.segments[1].lossText, "-100")

        // 4 * 510 = 2040 -> formatted with grouping
        XCTAssertEqual(summary.segments[2].lossPoints, 2040)
        XCTAssertEqual(summary.segments[2].lossText, "-2,040")

        // 1 * 1010 = 1010 -> formatted with grouping
        XCTAssertEqual(summary.segments[3].lossPoints, 1010)
        XCTAssertEqual(summary.segments[3].lossText, "-1,010")

        XCTAssertEqual(summary.noteAccuracies.map(\.label), ["TAP", "HOLD", "SLIDE", "AIR", "FLICK"])
        XCTAssertEqual(summary.noteAccuracies.map(\.valueText), ["99.85%", "-", "98.00%", "-", "100.00%"])

        // Zero total notes safety
        let zeroEntry = makeChuEntry(judgeCritical: 0, judgeJustice: 0, judgeAttack: 0, judgeMiss: 0)
        let zeroSummary = ChunithmRecentJudgeSummary(entry: zeroEntry)
        XCTAssertEqual(zeroSummary.totalNotes, 0)
        XCTAssertTrue(zeroSummary.segments.allSatisfy { $0.ratio == 0 && $0.lossPoints == nil })
    }

    // MARK: - 6. Game Theme, Chart Type Tag & Share Footer

    func testGameThemeChartTypeAndShareFooterText() {
        // Maimai uses maimai difficulty palette (index 1 yellow), Chunithm uses chunithm palette (index 1 orange).
        XCTAssertEqual(
            SongGameTheme(isMaimai: true).difficultyBaseRGB(for: 1),
            SongRGBColor(red255: 242, green255: 218, blue255: 71)
        )
        XCTAssertEqual(
            SongGameTheme(isMaimai: false).difficultyBaseRGB(for: 1),
            SongRGBColor(red255: 237, green255: 123, blue255: 33)
        )

        XCTAssertEqual(RecentPlayLogic.maimaiChartTypeTag(for: "dx")?.text, "DX")
        XCTAssertEqual(RecentPlayLogic.maimaiChartTypeTag(for: "DX")?.isDX, true)
        XCTAssertEqual(RecentPlayLogic.maimaiChartTypeTag(for: "SD")?.text, "标准")
        XCTAssertEqual(RecentPlayLogic.maimaiChartTypeTag(for: "sd")?.isDX, false)
        XCTAssertNil(RecentPlayLogic.maimaiChartTypeTag(for: "  "))

        XCTAssertEqual(
            RecentPlayLogic.shareFooterText(nickname: "Lumina", username: "user123"),
            "查分器 chafenqi · Lumina"
        )
        XCTAssertEqual(
            RecentPlayLogic.shareFooterText(nickname: "  ", username: "user123"),
            "查分器 chafenqi · user123"
        )
        XCTAssertEqual(
            RecentPlayLogic.shareFooterText(nickname: nil, username: " "),
            "查分器 chafenqi"
        )
    }

    // MARK: - 7. Song Resolution Priority & Precomputed Duplicate Titles

    func testResolveAssociatedMaimaiSongPriorityAndFallback() {
        let embeddedSong = makeMaiSong(musicId: 500, title: "Embedded", type: "SD")
        let catalogSDSong = makeMaiSong(musicId: 500, title: "Catalog SD", type: "SD")
        let catalogDXSong = makeMaiSong(musicId: 500, title: "Catalog DX", type: "DX")
        let catalog = [catalogSDSong, catalogDXSong]

        // 1. Prefer entry.associatedSong when present.
        let withAssociated = makeMaiEntry(musicId: 500, type: "DX", associatedSong: embeddedSong)
        let resolvedAssociated = RecentPlayLogic.resolveAssociatedMaimaiSong(for: withAssociated, in: catalog)
        XCTAssertEqual(resolvedAssociated?.title, "Embedded")

        // 2. When associatedSong is nil, match both musicId and type (case-insensitive).
        let unassociatedDX = makeMaiEntry(musicId: 500, type: "dx", associatedSong: nil)
        let resolvedExact = RecentPlayLogic.resolveAssociatedMaimaiSong(for: unassociatedDX, in: catalog)
        XCTAssertEqual(resolvedExact?.type, "DX")
        XCTAssertEqual(resolvedExact?.title, "Catalog DX")

        // 3. Fallback to musicId-only match when no exact type match exists.
        let otherTypeEntry = makeMaiEntry(musicId: 500, type: "UTAGE", associatedSong: nil)
        let resolvedFallback = RecentPlayLogic.resolveAssociatedMaimaiSong(for: otherTypeEntry, in: catalog)
        XCTAssertEqual(resolvedFallback?.musicId, 500)
        XCTAssertEqual(resolvedFallback?.title, "Catalog SD")

        // 4. Unknown musicId returns nil.
        let missingEntry = makeMaiEntry(musicId: 99999, type: "DX", associatedSong: nil)
        XCTAssertNil(RecentPlayLogic.resolveAssociatedMaimaiSong(for: missingEntry, in: catalog))
    }

    func testBuildSectionsWithPrecomputedDuplicateTitles() {
        let now = makeDate(year: 2026, month: 12, day: 6, hour: 20, minute: 0)
        let todayTs = Int(makeDate(year: 2026, month: 12, day: 6, hour: 15, minute: 0).timeIntervalSince1970)

        let dupDXSong = makeMaiSong(musicId: 10101, title: "Dup Title", type: "DX")
        let dupSDSong = makeMaiSong(musicId: 101, title: "Dup Title", type: "SD")
        let uniqueDXSong = makeMaiSong(musicId: 10202, title: "Unique DX", type: "DX")

        let entries = [
            makeMaiEntry(timestamp: todayTs, musicId: 10101, type: "DX", associatedSong: dupDXSong),
            makeMaiEntry(timestamp: todayTs - 30, musicId: 101, type: "SD", associatedSong: dupSDSong),
            makeMaiEntry(timestamp: todayTs - 60, musicId: 10202, type: "DX", associatedSong: uniqueDXSong)
        ]

        let duplicateTitles = RecentPlayLogic.duplicateMaimaiTitles(in: [dupDXSong, dupSDSong, uniqueDXSong])
        XCTAssertEqual(duplicateTitles, Set(["Dup Title"]))

        let built = RecentPlayLogic.buildSections(
            entries: entries,
            duplicateTitles: duplicateTitles,
            filter: RecentPlayFilter(),
            visibleLimit: 30,
            now: now,
            calendar: fixedCalendar
        )

        XCTAssertEqual(built.totalFilteredCount, 3)
        XCTAssertFalse(built.hasMore)
        XCTAssertEqual(built.sections.count, 1)
        XCTAssertEqual(built.sections[0].items.map(\.showDuplicateDXBadge), [true, false, false])
    }

    // MARK: - Batch 3: source change detection, row identity, paging, detail model

    private func pagingEntries(count: Int, startTs: Int, song: MaimaiSongData) -> [UserMaimaiRecentScoreEntry] {
        // Newest first; 7 plays per day, every 5th entry repeats the previous key exactly.
        (0..<count).map { i in
            let day = i / 7
            let ts = startTs - day * 86_400 - (i % 7) * 600
            let repeatsPrevious = i % 5 == 4
            return makeMaiEntry(
                timestamp: repeatsPrevious ? startTs - (i - 1) / 7 * 86_400 - ((i - 1) % 7) * 600 : ts,
                musicId: 101,
                difficulty: "Master",
                achievements: 99.0 + Double(i % 9) / 10,
                associatedSong: song
            )
        }
    }

    func testRecentSourceChangeDetectsSameCountReplacementAndCorrections() {
        let song = makeMaiSong(musicId: 101, title: "A")
        let base = [
            makeMaiEntry(timestamp: 300, musicId: 101, achievements: 99.0, associatedSong: song),
            makeMaiEntry(timestamp: 200, musicId: 101, achievements: 98.0, associatedSong: song)
        ]
        func snap(
            mai: [UserMaimaiRecentScoreEntry],
            songs: [MaimaiSongData]
        ) -> RecentSourceSnapshot {
            RecentSourceSnapshot(maiRecent: mai, chuRecent: [], maiSongs: songs)
        }
        let old = snap(mai: base, songs: [song])

        // identical content in a distinct buffer
        let same = snap(mai: Array(base.map { $0 }), songs: [song])
        XCTAssertTrue(RecentSourceChange.diff(old: old, new: same).isEmpty)

        // same count, first entry replaced, same timestamp
        var replaced = base
        replaced[0] = makeMaiEntry(timestamp: 300, musicId: 101, achievements: 100.5, associatedSong: song)
        XCTAssertEqual(RecentSourceChange.diff(old: old, new: snap(mai: replaced, songs: [song])), [.records])

        // same count, non-first entry corrected
        var corrected = base
        corrected[1] = makeMaiEntry(timestamp: 200, musicId: 101, achievements: 98.0, judgeStatus: "fc", associatedSong: song)
        XCTAssertEqual(RecentSourceChange.diff(old: old, new: snap(mai: corrected, songs: [song])), [.records])

        // library change: same count, different title
        let renamed = makeMaiSong(musicId: 101, title: "B")
        XCTAssertEqual(RecentSourceChange.diff(old: old, new: snap(mai: base, songs: [renamed])), [.library])

        // nothing to compare against -> everything
        XCTAssertEqual(RecentSourceChange.diff(old: nil, new: old), [.records, .library])
    }

    func testRowIDsStayStableWhenNewestRecordIsPrependedAndAreUnique() {
        let song = makeMaiSong(musicId: 101, title: "A")
        let ts = 1_764_742_920
        // Three plays with exactly the same key plus two distinct ones.
        let original = [
            makeMaiEntry(timestamp: ts, musicId: 101, achievements: 99.0, associatedSong: song),
            makeMaiEntry(timestamp: ts, musicId: 101, achievements: 99.1, associatedSong: song),
            makeMaiEntry(timestamp: ts, musicId: 101, achievements: 99.2, associatedSong: song),
            makeMaiEntry(timestamp: ts - 60, musicId: 101, difficulty: "Expert", associatedSong: song),
            makeMaiEntry(timestamp: ts - 120, musicId: 101, associatedSong: song)
        ]
        let newest = makeMaiEntry(timestamp: ts + 600, musicId: 101, associatedSong: song)
        let extended = [newest] + original

        func ids(_ entries: [UserMaimaiRecentScoreEntry]) -> [String] {
            let index = RecentPlayLogic.maimaiIndex(entries: entries, filter: RecentPlayFilter(), calendar: fixedCalendar)
            var sections: [RecentSessionSection<UserMaimaiRecentScoreEntry>] = []
            RecentPlayLogic.appendRows(
                to: &sections, index: index, range: 0..<index.totalFilteredCount,
                now: Date(timeIntervalSince1970: TimeInterval(ts + 3600)), calendar: fixedCalendar
            ) { element in
                RecentPlayLogic.maimaiRow(element: element, duplicateTitles: [], calendar: fixedCalendar) { $0 }
            }
            return sections.flatMap(\.items).map(\.id)
        }

        let before = ids(original)
        let after = ids(extended)
        XCTAssertEqual(Set(before).count, before.count)
        XCTAssertEqual(Set(after).count, after.count)
        XCTAssertEqual(Array(after.dropFirst()), before, "inserting at the head must not change older row IDs")
    }

    func testPagingTwiceMatchesSingleBuildAndOnlyBuildsNewRows() {
        let song = makeMaiSong(musicId: 101, title: "A")
        let now = makeDate(year: 2026, month: 12, day: 6, hour: 22, minute: 0)
        let startTs = Int(makeDate(year: 2026, month: 12, day: 6, hour: 14, minute: 0).timeIntervalSince1970)
        let entries = pagingEntries(count: 120, startTs: startTs, song: song)
        let index = RecentPlayLogic.maimaiIndex(entries: entries, filter: RecentPlayFilter(), calendar: fixedCalendar)

        var builtRows = 0
        func appender(_ sections: inout [RecentSessionSection<UserMaimaiRecentScoreEntry>], _ range: Range<Int>) {
            RecentPlayLogic.appendRows(to: &sections, index: index, range: range, now: now, calendar: fixedCalendar) { element in
                builtRows += 1
                return RecentPlayLogic.maimaiRow(element: element, duplicateTitles: [], calendar: fixedCalendar) { $0 }
            }
        }

        var paged: [RecentSessionSection<UserMaimaiRecentScoreEntry>] = []
        appender(&paged, 0..<30)
        XCTAssertEqual(builtRows, 30)
        appender(&paged, 30..<60)
        XCTAssertEqual(builtRows, 60, "second page builds only the new 30 rows")
        appender(&paged, 60..<90)
        XCTAssertEqual(builtRows, 90)

        var single: [RecentSessionSection<UserMaimaiRecentScoreEntry>] = []
        appender(&single, 0..<90)

        XCTAssertEqual(paged.map(\.id), single.map(\.id))
        XCTAssertEqual(paged.map(\.headerText), single.map(\.headerText))
        XCTAssertEqual(paged.map { $0.items.map(\.id) }, single.map { $0.items.map(\.id) })
        XCTAssertEqual(paged.map(\.totalCountInDay), single.map(\.totalCountInDay))
        XCTAssertEqual(paged.flatMap(\.items).count, 90)
        // no section is duplicated when a day straddles the page boundary
        XCTAssertEqual(Set(paged.map(\.id)).count, paged.count)
    }

    func testRecentDetailModelResolvesSongAndFormatting() {
        let song = makeMaiSong(musicId: 101, title: "Daybreak", artist: "Lumina", type: "DX")
        let entry = makeMaiEntry(timestamp: 1_764_742_920, musicId: 101, achievements: 100.8421, newRecord: true, judgeStatus: "ap")
        let model = RecentDetailModel.make(maiEntry: entry, songList: [song])
        XCTAssertEqual(model.title, "Daybreak")
        XCTAssertEqual(model.artist, "Lumina")
        XCTAssertEqual(model.scoreText, "100.8421%")
        XCTAssertTrue(model.isNewRecord)
        XCTAssertEqual(model.judgeBadgeText, "AP")
        XCTAssertEqual(model.songTaskIdentity, "mai-101-DX")
        XCTAssertNotNil(model.maimaiJudgeSummary)

        let missing = RecentDetailModel.make(maiEntry: entry, songList: [])
        XCTAssertEqual(missing.title, "曲目 #101")
        XCTAssertNil(missing.resolvedMaiSong)

        let chuSong = makeChuSong(musicId: 8001, title: "Chu", artist: "CA")
        let chuEntry = makeChuEntry(musicId: 8001)
        let chuModel = RecentDetailModel.make(chuEntry: chuEntry, musics: [chuSong])
        XCTAssertEqual(chuModel.title, "Chu")
        XCTAssertEqual(chuModel.songTaskIdentity, "chu-8001")
        XCTAssertNotNil(chuModel.chunithmJudgeSummary)
    }

    // MARK: - Batch 6 (RP4 / RP5 / RP7 / RP14 / RP17 / RP20)

    func testSectionHeaderTitleFollowsCurrentDayAfterMidnight() {
        let built = makeDate(year: 2026, month: 12, day: 6, hour: 23, minute: 50)
        let ts = Int(makeDate(year: 2026, month: 12, day: 6, hour: 20, minute: 0).timeIntervalSince1970)
        let entries = [makeMaiEntry(timestamp: ts), makeMaiEntry(timestamp: ts - 60, musicId: 102)]
        let result = RecentPlayLogic.buildSections(
            entries: entries, duplicateTitles: [], filter: RecentPlayFilter(),
            visibleLimit: 30, now: built, calendar: fixedCalendar
        )
        let section = result.sections[0]
        XCTAssertEqual(section.dynamicHeaderText(now: built, calendar: fixedCalendar), "今天 · 2 首")
        let nextDay = makeDate(year: 2026, month: 12, day: 7, hour: 0, minute: 5)
        XCTAssertEqual(section.dynamicHeaderText(now: nextDay, calendar: fixedCalendar), "昨天 · 2 首")
        let later = makeDate(year: 2026, month: 12, day: 9, hour: 8, minute: 0)
        XCTAssertEqual(section.dynamicHeaderText(now: later, calendar: fixedCalendar), "12 月 6 日 · 2 首")
        XCTAssertEqual(section.countText, "2 首")
        XCTAssertEqual(section.dynamicTitleText(now: later, calendar: fixedCalendar), "12 月 6 日")
    }

    func testChunithmWorldsEndFilterOptionMatchesOnlyWorldsEndRecords() {
        let we = makeChuEntry(musicId: 8100, difficulty: "worldsend")
        let ultima = makeChuEntry(musicId: 8001, difficulty: "Ultima")
        let master = makeChuEntry(musicId: 8001, difficulty: "Master")

        let weFilter = RecentPlayFilter(difficultyLevelIndex: RecentPlayFilter.chunithmWorldsEndIndex)
        XCTAssertTrue(weFilter.matches(chunithm: we))
        XCTAssertFalse(weFilter.matches(chunithm: ultima))
        XCTAssertFalse(weFilter.matches(chunithm: master))

        let ultimaFilter = RecentPlayFilter(difficultyLevelIndex: 4)
        XCTAssertTrue(ultimaFilter.matches(chunithm: ultima))
        XCTAssertFalse(ultimaFilter.matches(chunithm: we))
    }

    func testSearchMatchesArtistAndMusicIdWithoutAssociatedSong() {
        let song = makeMaiSong(musicId: 101, title: "Daybreak", artist: "Lumina")
        let associated = makeMaiEntry(musicId: 101, associatedSong: song)
        let orphan = makeMaiEntry(musicId: 123)

        XCTAssertTrue(RecentPlayFilter(query: "lumina").matches(maimai: associated))
        XCTAssertFalse(RecentPlayFilter(query: "lumina").matches(maimai: orphan))
        XCTAssertTrue(RecentPlayFilter(query: "#123").matches(maimai: orphan))
        XCTAssertTrue(RecentPlayFilter(query: "123").matches(maimai: orphan))
        XCTAssertTrue(RecentPlayFilter(query: " # 123 ").matches(maimai: orphan))
        XCTAssertFalse(RecentPlayFilter(query: "124").matches(maimai: orphan))
        XCTAssertFalse(RecentPlayFilter(query: "#12").matches(maimai: orphan))

        let chuOrphan = makeChuEntry(musicId: 8123)
        XCTAssertTrue(RecentPlayFilter(query: "#8123").matches(chunithm: chuOrphan))
        XCTAssertFalse(RecentPlayFilter(query: "#8124").matches(chunithm: chuOrphan))
        XCTAssertEqual(RecentPlayFilter.searchPrompt, "搜索曲名、曲师或曲目编号")
    }

    func testEmptyResultActionsDistinguishSearchAndFilters() {
        XCTAssertEqual(RecentPlayFilter(query: "abc").emptyResultActions, [.clearSearch])
        XCTAssertEqual(RecentPlayFilter(onlyNewRecord: true).emptyResultActions, [.resetFilters])
        XCTAssertEqual(RecentPlayFilter(query: "abc", onlyNewRecord: true).emptyResultActions, [.clearSearch, .resetFilters])
        XCTAssertEqual(RecentPlayFilter().emptyResultActions, [])

        var filter = RecentPlayFilter(query: "abc", onlyNewRecord: true, difficultyLevelIndex: 3)
        filter.resetFilters()
        XCTAssertEqual(filter.query, "abc")
        XCTAssertFalse(filter.isActive)
        filter.clearSearch()
        XCTAssertEqual(filter.query, "")
    }

    func testRowKeepsSyncAndJudgeBothReachableForAccessibility() {
        let song = makeMaiSong(musicId: 101, title: "Daybreak", artist: "Lumina")
        let entry = makeMaiEntry(musicId: 101, judgeStatus: "fc", syncStatus: "fsd", associatedSong: song)
        let result = RecentPlayLogic.buildSections(
            entries: [entry], duplicateTitles: [], visibleLimit: 30,
            now: makeDate(year: 2026, month: 12, day: 6), calendar: fixedCalendar
        )
        let item = result.sections[0].items[0]
        XCTAssertEqual(item.statusBadgeText, "FC")
        XCTAssertEqual(item.statusBadgeStyle, .judge)
        XCTAssertNotNil(item.syncText)
        XCTAssertTrue(item.accessibilitySummary.contains("FC"))
        XCTAssertTrue(item.accessibilitySummary.contains(item.syncText ?? "?"))
        XCTAssertTrue(item.accessibilitySummary.contains("Daybreak"))
    }

    func testWorldsEndRecordDoesNotFallBackToRegularSongWithSameID() {
        let regular = makeChuSong(musicId: 42, title: "Regular 42")
        let we = makeChuEntry(musicId: 42, difficulty: "worldsend")
        XCTAssertNil(RecentPlayLogic.resolveAssociatedChunithmSong(for: we, in: [regular]))

        let model = RecentDetailModel.make(chuEntry: we, musics: [regular])
        XCTAssertNil(model.resolvedChuSong)
        XCTAssertNil(model.coverURL)
        XCTAssertEqual(model.title, "曲目 #42")
        XCTAssertEqual(model.songTaskIdentity, "none")

        let normal = makeChuEntry(musicId: 42, difficulty: "Master")
        XCTAssertEqual(RecentPlayLogic.resolveAssociatedChunithmSong(for: normal, in: [regular])?.title, "Regular 42")

        // Row of an unassociated WE record: placeholder title and no cover URL.
        let index = RecentPlayLogic.chunithmIndex(entries: [we], filter: RecentPlayFilter(), calendar: fixedCalendar)
        let row = RecentPlayLogic.chunithmRow(element: index.elements[0], calendar: fixedCalendar) { $0 }
        XCTAssertEqual(row.title, "曲目 #42")
        XCTAssertNil(row.coverURL)
    }

    // MARK: - Batch 7 (X1 / RP6 / RP8 / RP9 / RP18)

    func testMaimaiRowWithoutAssociatedSongHasNoCoverURL() {
        let entry = makeMaiEntry(musicId: 321)
        let index = RecentPlayLogic.maimaiIndex(entries: [entry], filter: RecentPlayFilter(), calendar: fixedCalendar)
        let row = RecentPlayLogic.maimaiRow(element: index.elements[0], duplicateTitles: [], calendar: fixedCalendar) { $0 }
        XCTAssertNil(row.coverURL)
        XCTAssertEqual(row.title, "曲目 #321")

        let song = makeMaiSong(musicId: 101)
        let withSong = makeMaiEntry(musicId: 101, associatedSong: song)
        let index2 = RecentPlayLogic.maimaiIndex(entries: [withSong], filter: RecentPlayFilter(), calendar: fixedCalendar)
        let row2 = RecentPlayLogic.maimaiRow(element: index2.elements[0], duplicateTitles: [], calendar: fixedCalendar) { $0 }
        XCTAssertNotNil(row2.coverURL)

        let model = RecentDetailModel.make(maiEntry: entry, songList: [])
        XCTAssertNil(model.coverURL)
    }

    func testCoverSaveMessageFollowsCallbackResult() {
        XCTAssertEqual(RecentPlayLogic.coverSaveMessage(error: nil).title, "已保存")
        XCTAssertTrue(RecentPlayLogic.coverSaveMessage(error: nil).isSuccess)
        let failed = RecentPlayLogic.coverSaveMessage(error: URLError(.cancelled))
        XCTAssertFalse(failed.isSuccess)
        XCTAssertEqual(failed.title, "保存失败，请检查相册权限")
    }

    func testImageSaverReportsCallbackOutcome() {
        let saver = ImageSaver()
        var successes = 0
        var failures = 0
        saver.successHandler = { successes += 1 }
        saver.errorHandler = { _ in failures += 1 }
        let context = UnsafeRawPointer(bitPattern: 1)!
        saver.saveCompleted(UIImage(), didFinishSavingWithError: nil, contextInfo: context)
        saver.saveCompleted(UIImage(), didFinishSavingWithError: URLError(.cancelled), contextInfo: context)
        XCTAssertEqual(successes, 1)
        XCTAssertEqual(failures, 1)
    }

    func testMaimaiPreviewActionDistinguishesLoadingFailureAndMissingChart() {
        typealias A = RecentPlayLogic.MaimaiPreviewAction
        XCTAssertEqual(RecentPlayLogic.maimaiPreviewAction(availability: .loading, levelIndex: 3), A.wait)
        XCTAssertEqual(RecentPlayLogic.maimaiPreviewAction(availability: .failed, levelIndex: 3), A.retry)
        XCTAssertEqual(RecentPlayLogic.maimaiPreviewAction(availability: .loaded([2, 3]), levelIndex: 3), A.open)
        XCTAssertEqual(RecentPlayLogic.maimaiPreviewAction(availability: .loaded([2]), levelIndex: 3), A.noChart)
        XCTAssertEqual(RecentPlayLogic.maimaiPreviewAction(availability: .loaded([]), levelIndex: 0), A.noChart)
    }

    func testAwaitWithTimeoutReturnsNilForSlowWorkAndValueForFastWork() async {
        let fast: Int? = await RecentPlayLogic.awaitWithTimeout(seconds: 1) { 7 }
        XCTAssertEqual(fast, 7)
        let start = Date()
        let slow: Int? = await RecentPlayLogic.awaitWithTimeout(seconds: 0.2) {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            return 1
        }
        XCTAssertNil(slow)
        XCTAssertLessThan(Date().timeIntervalSince(start), 2)
    }

    @MainActor
    func testShareCardSizeIgnoresSystemDynamicType() {
        func render(_ size: DynamicTypeSize) -> CGSize? {
            let card = RecentShareCardView(
                title: "Daybreak", artist: "Lumina", theme: .maimai,
                difficultyOption: nil, chartTypeTag: nil, playTimeText: "刚刚",
                scoreText: "100.8421%", isNewRecord: true, gradeText: "SSS+",
                judgeBadgeText: "AP", syncBadgeText: nil, clearBadgeText: nil,
                coverImage: nil, ambientImage: nil, palette: nil,
                maimaiJudge: nil, maimaiSync: nil, chunithmJudge: nil,
                footerText: "查分器 chafenqi"
            )
            .environment(\.dynamicTypeSize, size)
            return RecentShareCardView.renderImage(card)?.size
        }
        let normal = render(.large)
        let huge = render(.accessibility3)
        XCTAssertNotNil(normal)
        XCTAssertEqual(normal?.width, RecentShareCardView.cardWidth)
        XCTAssertEqual(normal, huge)
    }
}
