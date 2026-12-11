//
//  DeltaRedesignTests.swift
//  chafenqiTests
//

import Foundation
import SwiftUI
import Testing
@testable import chafenqi

struct DeltaRedesignTests {

    // MARK: - Fixtures

    private static var shanghaiCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
        return calendar
    }

    private static func makeDate(
        _ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0, _ second: Int = 0
    ) -> Date {
        let components = DateComponents(
            timeZone: shanghaiCalendar.timeZone,
            year: year, month: month, day: day,
            hour: hour, minute: minute, second: second
        )
        return shanghaiCalendar.date(from: components)!
    }

    private static func makeTimestamp(
        _ year: Int, _ month: Int, _ day: Int, _ hour: Int = 14, _ minute: Int = 30, _ second: Int = 0
    ) -> Int {
        Int(makeDate(year, month, day, hour, minute, second).timeIntervalSince1970)
    }

    private static func makeMaiSong(
        musicId: Int = 101,
        title: String = "Night Signal",
        artist: String = "Lumina",
        type: String = "DX"
    ) -> MaimaiSongData {
        MaimaiSongData(
            musicId: musicId,
            title: title,
            type: type,
            constants: [4.0, 7.5, 11.8, 13.8, 14.6],
            level: ["4", "7+", "11+", "13+", "14+"],
            charts: [],
            coverId: musicId,
            basicInfo: MaimaiSongData.MaimaiSongBasicInfo(
                title: title,
                artist: artist,
                genre: "POPS",
                bpm: 180,
                version: 24000,
                isNew: false
            )
        )
    }

    private static func makeMaiRecent(
        timestamp: Int,
        musicId: Int = 101,
        difficulty: String = "Master",
        type: String = "DX",
        achievements: Double = 100.6214,
        newRecord: Bool = false,
        judgeStatus: String = "",
        syncStatus: String = "",
        song: MaimaiSongData? = nil
    ) -> UserMaimaiRecentScoreEntry {
        UserMaimaiRecentScoreEntry(
            timestamp: timestamp,
            musicId: musicId,
            difficulty: difficulty,
            type: type,
            achievements: achievements,
            newRecord: newRecord,
            dxScore: 0,
            judgeStatus: judgeStatus,
            syncStatus: syncStatus,
            noteTap: [],
            noteHold: [],
            noteSlide: [],
            noteTouch: [],
            noteBreak: [],
            maxCombo: "",
            maxSync: "",
            players: [],
            associatedSong: song
        )
    }

    private static func makeMaiPlayerInfo(
        timestamp: Int,
        rating: Int,
        playCount: Int
    ) -> UserMaimaiPlayerInfoEntry {
        UserMaimaiPlayerInfoEntry(
            timestamp: timestamp,
            nickname: "Lumina",
            trophy: "",
            rating: rating,
            maxRating: rating,
            stars: 0,
            charUrl: "",
            gradeUrl: "",
            playCount: playCount,
            stats: ""
        )
    }

    private static func makeChuSong(
        musicId: Int = 801,
        title: String = "Forsaken Tale",
        artist: String = "t+pazolite"
    ) -> ChunithmMusicData {
        let c0 = ChunithmMusicData.Charts.Chart(enabled: true, constant: 4.0, level: "4", charter: "A")
        let c1 = ChunithmMusicData.Charts.Chart(enabled: true, constant: 8.5, level: "8+", charter: "B")
        let c2 = ChunithmMusicData.Charts.Chart(enabled: true, constant: 12.2, level: "12", charter: "C")
        let c3 = ChunithmMusicData.Charts.Chart(enabled: true, constant: 14.8, level: "14+", charter: "D")
        let c4 = ChunithmMusicData.Charts.Chart(enabled: true, constant: 15.1, level: "15", charter: "E")
        let we = ChunithmMusicData.Charts.WEChart(enabled: false, constant: 0.0, level: "", charter: nil, wetype: nil, wediff: 0)
        return ChunithmMusicData(
            musicID: musicId,
            title: title,
            artist: artist,
            genre: "ORIGINAL",
            bpm: 200,
            from: "NEW",
            charts: ChunithmMusicData.Charts(
                basic: c0, advanced: c1, expert: c2, master: c3, ultima: c4, worldsend: we
            )
        )
    }

    private static func makeChuRecent(
        timestamp: Int,
        musicId: Int = 801,
        difficulty: String = "Master",
        score: Int = 1_008_450,
        newRecord: Bool = false,
        judgeStatus: String = "",
        chainStatus: String = "",
        song: ChunithmMusicData? = nil
    ) -> UserChunithmRecentScoreEntry {
        UserChunithmRecentScoreEntry(
            timestamp: timestamp,
            musicId: musicId,
            difficulty: difficulty,
            score: score,
            newRecord: newRecord,
            judgeCritical: 0,
            judgeJustice: 0,
            judgeAttack: 0,
            judgeMiss: 0,
            noteTap: "",
            noteHold: "",
            noteSlide: "",
            noteAir: "",
            noteFlick: "",
            rankIndex: 0,
            clearStatus: "",
            judgeStatus: judgeStatus,
            chainStatus: chainStatus,
            associatedSong: song
        )
    }

    private static func makeChuPlayerInfo(
        timestamp: Int,
        rating: Double,
        playCount: Int,
        rawOverpower: Double = 68420.50,
        totalGold: Int = 1_800_000
    ) -> UserChunithmPlayerInfo {
        UserChunithmPlayerInfo(
            timestamp: timestamp,
            nickname: "Lumina",
            level: "1",
            trophy: "",
            plate: "",
            dan: 0,
            ribbon: 0,
            rating: rating,
            maxRating: rating,
            rawOverpower: rawOverpower,
            percentOverpower: 50.0,
            lastPlayedDate: 0,
            friendCode: "",
            currentGold: 0,
            totalGold: totalGold,
            playCount: playCount,
            charName: "",
            charUrl: "",
            charRank: "",
            charExp: 0,
            charIllust: "",
            ghostStatue: 0,
            silverStatue: 0,
            goldStatue: 0,
            rainbowStatue: 0
        )
    }

    // MARK: - 1. DeltaSessionItem & Builders

    @Test func maimaiSessionsNormalizeSortedFieldsSnapshotsAndEmptyEdges() throws {
        let calendar = Self.shanghaiCalendar
        #expect(DeltaRedesignLogic.maimaiSessions(from: CFQMaimaiDayRecords(), calendar: calendar).isEmpty)

        // Day 1 (2026-11-19 Thu): 1 song, has snapshot, no previous day -> hasDelta == false
        let d1Start = Self.makeTimestamp(2026, 11, 19, 18, 45)
        // Day 2 (2026-12-04 Fri): 2 songs spanning 1h 02m, missing latestDelta snapshot -> hasSnapshot == false
        let d2Start = Self.makeTimestamp(2026, 12, 4, 19, 15)
        let d2End = Self.makeTimestamp(2026, 12, 4, 20, 17)
        // Day 3 (2026-12-06 Sun): 2 songs spanning 40m, has snapshot, but previous day (Day 2) lacked snapshot -> hasDelta == false
        let d3Start = Self.makeTimestamp(2026, 12, 6, 15, 10)
        let d3End = Self.makeTimestamp(2026, 12, 6, 15, 50)
        // Day 4 (2026-12-07 Mon): 3 songs spanning 60m, has snapshot and previous day (Day 3) snapshot -> hasDelta == true (+18)
        let d4Start = Self.makeTimestamp(2026, 12, 7, 18, 40)
        let d4Mid = Self.makeTimestamp(2026, 12, 7, 19, 10)
        let d4End = Self.makeTimestamp(2026, 12, 7, 19, 40)

        let recents = [
            Self.makeMaiRecent(timestamp: d4End, achievements: 100.8000, newRecord: true),
            Self.makeMaiRecent(timestamp: d4Start, achievements: 100.2000, newRecord: false),
            Self.makeMaiRecent(timestamp: d4Mid, achievements: 100.5000, newRecord: true),
            Self.makeMaiRecent(timestamp: d3End, achievements: 99.5000),
            Self.makeMaiRecent(timestamp: d3Start, achievements: 99.5000),
            Self.makeMaiRecent(timestamp: d2End, achievements: 100.0000, newRecord: true),
            Self.makeMaiRecent(timestamp: d2Start, achievements: 99.0000),
            Self.makeMaiRecent(timestamp: d1Start, achievements: 98.5000),
        ]
        let infos = [
            Self.makeMaiPlayerInfo(timestamp: d1Start, rating: 15716, playCount: 1198),
            Self.makeMaiPlayerInfo(timestamp: d3End, rating: 15822, playCount: 1298),
            Self.makeMaiPlayerInfo(timestamp: d4End, rating: 15840, playCount: 1314),
        ]

        let dayRecords = CFQMaimaiDayRecords(recents: recents, deltas: infos, calendar: calendar)
        let sessions = DeltaRedesignLogic.maimaiSessions(
            from: dayRecords,
            pricePerTrack: "1.5",
            calendar: calendar
        )

        try #require(sessions.count == 4)
        #expect(sessions.map(\.index) == [0, 1, 2, 3])
        #expect(sessions.map(\.dayKey) == ["2026-11-19", "2026-12-04", "2026-12-06", "2026-12-07"])

        // Single-entry first day
        let first = sessions[0]
        #expect(first.isMaimai == true)
        #expect(first.dateText == "11月19日")
        #expect(first.fullDateText == "2026年11月19日")
        #expect(first.shortDayText == "19日")
        #expect(first.weekdayText == "周四")
        #expect(first.timeRangeText == "18:45")
        #expect(first.durationText == "<1m")
        #expect(first.hasSnapshot == true)
        #expect(first.hasDelta == false)
        #expect(first.ratingText == "15,716")
        #expect(first.ratingDeltaText == "持平")
        #expect(first.ratingTrend == .flat)
        #expect(first.totalPlayCountText == "1,198")
        #expect(first.playCountDeltaText == nil)
        #expect(first.estimatedCostText == "¥1.50")
        #expect(first.overpowerDelta == nil)
        #expect(first.totalGoldDelta == nil)
        #expect(first.goldDeltaText == nil)

        // Missing snapshot day degrades gracefully while preserving local play metrics
        let noSnapshot = sessions[1]
        #expect(noSnapshot.hasSnapshot == false)
        #expect(noSnapshot.hasDelta == false)
        #expect(noSnapshot.ratingValue == nil)
        #expect(noSnapshot.ratingText == "—")
        #expect(noSnapshot.ratingDeltaText == "无快照")
        #expect(noSnapshot.ratingTrend == .flat)
        #expect(noSnapshot.totalPlayCount == nil)
        #expect(noSnapshot.totalPlayCountText == "—")
        #expect(noSnapshot.playCountDelta == nil)
        #expect(noSnapshot.playCountDeltaText == nil)
        #expect(noSnapshot.playCount == 2)
        #expect(noSnapshot.timeRangeText == "19:15 – 20:17")
        #expect(noSnapshot.durationText == "1h 02m")
        #expect(noSnapshot.playCountText == "2 首")
        #expect(noSnapshot.rowSubtitleText == "1h 02m")
        #expect(noSnapshot.rowTitleText == noSnapshot.dateText + " " + noSnapshot.weekdayText)
        #expect(noSnapshot.rowBadgeCountText == "2")
        #expect(noSnapshot.averageScoreText == "99.5000%")
        #expect(noSnapshot.newRecordCount == 1)
        #expect(noSnapshot.estimatedCostText == "¥3")

        // Day with snapshot and valid delta
        let latest = sessions[3]
        #expect(latest.weekdayText == "周一")
        #expect(latest.timeRangeText == "18:40 – 19:40")
        #expect(latest.durationText == "1h 00m")
        #expect(latest.hasSnapshot == true)
        #expect(latest.hasDelta == true)
        #expect(latest.ratingText == "15,840")
        #expect(latest.ratingDeltaText == "+18")
        #expect(latest.ratingTrend == .up)
        #expect(latest.totalPlayCountText == "1,314")
        #expect(latest.playCountDelta == 16)
        #expect(latest.playCountDeltaText == "+16")
        #expect(latest.averageScoreText == "100.5000%")
        #expect(latest.newRecordCount == 2)
        #expect(latest.estimatedCostText == "¥4.50")
        #expect(latest.d4NavigationTitle == "12月7日")
        #expect(latest.d5NavigationTitle == "12月7日 游玩")
    }

    @Test func singleRecordAndChunithmOverpowerGoldDeltas() throws {
        let calendar = Self.shanghaiCalendar
        #expect(DeltaRedesignLogic.chunithmSessions(from: CFQChunithmDayRecords(), calendar: calendar).isEmpty)

        // Single-session Chunithm edge case
        let t0 = Self.makeTimestamp(2026, 12, 3, 19, 50)
        let singleChu = CFQChunithmDayRecords(
            recents: [Self.makeChuRecent(timestamp: t0, score: 1_007_500)],
            deltas: [Self.makeChuPlayerInfo(timestamp: t0, rating: 16.42, playCount: 908, rawOverpower: 68324.20, totalGold: 1_836_400)],
            calendar: calendar
        )
        let singleItems = DeltaRedesignLogic.chunithmSessions(from: singleChu, pricePerTrack: "2", calendar: calendar)
        try #require(singleItems.count == 1)
        #expect(singleItems[0].isMaimai == false)
        #expect(singleItems[0].ratingText == "16.42")
        #expect(singleItems[0].hasSnapshot == true)
        #expect(singleItems[0].hasDelta == false)
        #expect(singleItems[0].overpowerDeltaText == "—")
        #expect(singleItems[0].goldDeltaText == nil)
        #expect(singleItems[0].estimatedCostText == "¥2")

        // Multi-day Chunithm with overpowerDelta & totalGoldDelta (positive and zero/negative)
        let t1Start = Self.makeTimestamp(2026, 12, 5, 14, 20)
        let t1End = Self.makeTimestamp(2026, 12, 5, 15, 12)
        let t2 = Self.makeTimestamp(2026, 12, 7, 19, 10)
        let chuRecords = CFQChunithmDayRecords(
            recents: [
                Self.makeChuRecent(timestamp: t0, score: 1_005_000),
                Self.makeChuRecent(timestamp: t1End, score: 1_008_000, newRecord: true),
                Self.makeChuRecent(timestamp: t1Start, score: 1_006_000),
                Self.makeChuRecent(timestamp: t2, score: 1_004_000),
            ],
            deltas: [
                Self.makeChuPlayerInfo(timestamp: t0, rating: 16.42, playCount: 908, rawOverpower: 68324.20, totalGold: 1_836_400),
                Self.makeChuPlayerInfo(timestamp: t1End, rating: 16.48, playCount: 922, rawOverpower: 68467.05, totalGold: 1_861_900),
                Self.makeChuPlayerInfo(timestamp: t2, rating: 16.47, playCount: 922, rawOverpower: 68467.05, totalGold: 1_860_000),
            ],
            calendar: calendar
        )
        let sessions = DeltaRedesignLogic.chunithmSessions(from: chuRecords, calendar: calendar)
        try #require(sessions.count == 3)

        let sat = sessions[1]
        #expect(sat.weekdayText == "周六")
        #expect(sat.timeRangeText == "14:20 – 15:12")
        #expect(sat.durationText == "52m")
        #expect(sat.ratingText == "16.48")
        #expect(sat.ratingDeltaText == "+0.06")
        #expect(sat.ratingTrend == .up)
        #expect(sat.overpowerDeltaText == "+142.85")
        #expect(sat.overpowerTrend == .up)
        #expect(sat.totalGoldDelta == 25_500)
        #expect(sat.goldDeltaText == "金币 +25,500")
        #expect(sat.averageScoreText == "1,007,000")

        // Negative rating, zero OP/PC delta, negative gold delta -> goldDeltaText nil
        let mon = sessions[2]
        #expect(mon.ratingDeltaText == "-0.01")
        #expect(mon.ratingTrend == .down)
        #expect(mon.playCountDeltaText == "±0")
        #expect(mon.overpowerDeltaText == "±0.00")
        #expect(mon.overpowerTrend == .flat)
        #expect(mon.totalGoldDelta == -1_900)
        #expect(mon.goldDeltaText == nil)
    }

    // MARK: - 2. DeltaOverviewMetrics

    @Test func overviewMetricsChunithmPositiveGrowthRegressionUsesCountMinusOne() throws {
        let calendar = Self.shanghaiCalendar
        // Regression test: previously DeltaListView swapped first/last and divided by count,
        // producing a negative average growth for an increasing Chunithm Rating sequence.
        let ratings: [(day: Int, rating: Double)] = [
            (1, 16.05), (2, 16.10), // outside suffix(7)
            (3, 16.20), (4, 16.24), (5, 16.29), (6, 16.34), (7, 16.39), (8, 16.43), (9, 16.48),
        ]
        var recents: [UserChunithmRecentScoreEntry] = []
        var infos: [UserChunithmPlayerInfo] = []
        for (idx, item) in ratings.enumerated() {
            let ts = Self.makeTimestamp(2026, 11, item.day, 15, 0)
            recents.append(Self.makeChuRecent(timestamp: ts))
            recents.append(Self.makeChuRecent(timestamp: ts + 600))
            infos.append(Self.makeChuPlayerInfo(timestamp: ts + 600, rating: item.rating, playCount: 100 + idx * 2))
        }

        let dayRecords = CFQChunithmDayRecords(recents: recents, deltas: infos, calendar: calendar)
        let sessions = DeltaRedesignLogic.chunithmSessions(from: dayRecords, pricePerTrack: "2", calendar: calendar)
        let metrics = DeltaOverviewMetrics.make(sessions: sessions, isMaimai: false, pricePerTrack: "2")

        #expect(metrics.attendanceDays == 9)
        #expect(metrics.totalPlayCount == 18)
        #expect(metrics.totalEstimatedCostText == "¥36")
        #expect(metrics.dailyAveragePlaysText == "2.0 首")

        // Recent 7 snapshots: 16.20 -> 16.48 over 7 snapshots => (16.48 - 16.20) / (7 - 1) = +0.046666...
        let growth = try #require(metrics.recentAverageRatingGrowth)
        #expect(growth > 0)
        #expect(abs(growth - (0.28 / 6.0)) < 0.0001)
        #expect(metrics.recentAverageRatingGrowthText == "+0.047/次")
        #expect(metrics.recentAverageRatingGrowthTrend == .up)
    }

    @Test func overviewMetricsMaimaiTrendsAndInsufficientSnapshotEdges() throws {
        let calendar = Self.shanghaiCalendar

        func makeMaiSeries(_ ratings: [Int?]) -> [DeltaSessionItem] {
            var recents: [UserMaimaiRecentScoreEntry] = []
            var infos: [UserMaimaiPlayerInfoEntry] = []
            for (offset, rating) in ratings.enumerated() {
                let ts = Self.makeTimestamp(2026, 12, offset + 1, 14, 0)
                recents.append(Self.makeMaiRecent(timestamp: ts))
                if let rating {
                    infos.append(Self.makeMaiPlayerInfo(timestamp: ts, rating: rating, playCount: 100 + offset))
                }
            }
            return DeltaRedesignLogic.maimaiSessions(
                from: CFQMaimaiDayRecords(recents: recents, deltas: infos, calendar: calendar),
                calendar: calendar
            )
        }

        // Empty
        let emptyMetrics = DeltaOverviewMetrics.make(sessions: [], isMaimai: true, pricePerTrack: "1")
        #expect(emptyMetrics.attendanceDays == 0)
        #expect(emptyMetrics.totalPlayCount == 0)
        #expect(emptyMetrics.totalEstimatedCostText == "¥0")
        #expect(emptyMetrics.dailyAveragePlaysText == "—")
        #expect(emptyMetrics.recentAverageRatingGrowth == nil)
        #expect(emptyMetrics.recentAverageRatingGrowthText == "—")
        #expect(emptyMetrics.recentAverageRatingGrowthTrend == .flat)

        // Single valid snapshot + one missing-snapshot day -> < 2 valid snapshots -> "—"
        let singleValid = makeMaiSeries([15800, nil])
        let insufficientMetrics = DeltaOverviewMetrics.make(sessions: singleValid, isMaimai: true)
        #expect(insufficientMetrics.recentAverageRatingGrowth == nil)
        #expect(insufficientMetrics.recentAverageRatingGrowthText == "—")
        #expect(insufficientMetrics.recentAverageRatingGrowthTrend == .flat)

        // 7 sessions where 1 lacks snapshot -> 6 valid snapshots -> denominator 5: (15850 - 15750) / 5 = +20.0/次
        let withGap = makeMaiSeries([15750, 15770, nil, 15810, 15830, 15840, 15850])
        let gapMetrics = DeltaOverviewMetrics.make(sessions: withGap, isMaimai: true)
        let gapGrowth = try #require(gapMetrics.recentAverageRatingGrowth)
        #expect(abs(gapGrowth - 20.0) < 0.0001)
        #expect(gapMetrics.recentAverageRatingGrowthText == "+20.0/次")
        #expect(gapMetrics.recentAverageRatingGrowthTrend == .up)

        // Decreasing sequence
        let downMetrics = DeltaOverviewMetrics.make(sessions: makeMaiSeries([15800, 15785, 15770]), isMaimai: true)
        #expect(downMetrics.recentAverageRatingGrowthText == "-15.0/次")
        #expect(downMetrics.recentAverageRatingGrowthTrend == .down)

        // Flat sequence
        let flatMetrics = DeltaOverviewMetrics.make(sessions: makeMaiSeries([15800, 15800, 15800]), isMaimai: true)
        #expect(flatMetrics.recentAverageRatingGrowthText == "±0.0/次")
        #expect(flatMetrics.recentAverageRatingGrowthTrend == .flat)
    }

    // MARK: - 3. DeltaChartLogic

    private static func makeMaimai15DaySessions() -> [DeltaSessionItem] {
        let calendar = shanghaiCalendar
        var recents: [UserMaimaiRecentScoreEntry] = []
        var infos: [UserMaimaiPlayerInfoEntry] = []
        for idx in 0..<15 {
            let day = 1 + idx
            let start = makeTimestamp(2026, 11, day, 14, 0)
            let count = (idx == 10) ? 24 : 10 + (idx % 5)
            for track in 0..<count {
                recents.append(makeMaiRecent(timestamp: start + track * 240))
            }
            // Session at idx == 12 has no snapshot to verify automatic skipping in D3
            if idx != 12 {
                infos.append(makeMaiPlayerInfo(timestamp: start + (count - 1) * 240, rating: 15700 + idx * 10, playCount: 1000 + idx * 12))
            }
        }
        return DeltaRedesignLogic.maimaiSessions(
            from: CFQMaimaiDayRecords(recents: recents, deltas: infos, calendar: calendar),
            pricePerTrack: "2",
            calendar: calendar
        )
    }

    @Test func chartLogicFiltersRangesNormalizesInvertedCustomDatesAndFormatsReadouts() throws {
        let calendar = Self.shanghaiCalendar
        let sessions = Self.makeMaimai15DaySessions()
        try #require(sessions.count == 15)

        // 7次
        let last7 = DeltaChartLogic.filteredSessions(from: sessions, range: .recent7, calendar: calendar)
        #expect(last7.count == 7)
        #expect(last7.first?.day == 9)
        #expect(last7.last?.day == 15)

        let d2Idle7 = DeltaChartLogic.readout(
            chartKind: .playCount,
            range: .recent7,
            filteredSessions: last7,
            selectedSessionID: nil,
            isMaimai: true
        )
        #expect(d2Idle7.isPinned == false)
        #expect(d2Idle7.subtitleText == "近 7 次出勤 · 单日最高 24 首")
        #expect(d2Idle7.subtitleText.contains("天") == false)
        #expect(d2Idle7.primaryText.hasPrefix("日均 "))
        #expect(d2Idle7.primaryText.contains("¥") == false)
        #expect(d2Idle7.subtitleText.contains("¥") == false)

        // 14次
        let last14 = DeltaChartLogic.filteredSessions(from: sessions, range: .recent14, calendar: calendar)
        #expect(last14.count == 14)

        // 全部
        let all = DeltaChartLogic.filteredSessions(from: sessions, range: .all, calendar: calendar)
        #expect(all.count == 15)
        let d2IdleAll = DeltaChartLogic.readout(
            chartKind: .playCount,
            range: .all,
            filteredSessions: all,
            selectedSessionID: nil,
            isMaimai: true
        )
        #expect(d2IdleAll.subtitleText == "全部 15 次出勤 · 单日最高 24 首")

        // Inverted custom dates (end earlier than start, with arbitrary time-of-day) -> auto normalized closed natural-day range
        let invertedStart = Self.makeDate(2026, 11, 10, 23, 30)
        let invertedEnd = Self.makeDate(2026, 11, 5, 18, 0)
        let normalized = DeltaChartLogic.normalizedCustomRange(start: invertedStart, end: invertedEnd, calendar: calendar)
        #expect(normalized.lowerBound == Self.makeDate(2026, 11, 5, 0, 0))
        #expect(normalized.upperBound == Self.makeDate(2026, 11, 10, 0, 0))

        let customRange = DeltaChartRange.custom(start: invertedStart, end: invertedEnd)
        let customFiltered = DeltaChartLogic.filteredSessions(from: sessions, range: customRange, calendar: calendar)
        #expect(customFiltered.map(\.day) == [5, 6, 7, 8, 9, 10])

        let d2IdleCustom = DeltaChartLogic.readout(
            chartKind: .playCount,
            range: customRange,
            filteredSessions: customFiltered,
            selectedSessionID: nil,
            isMaimai: true
        )
        #expect(d2IdleCustom.subtitleText == "区间内 6 次出勤 · 单日最高 14 首")

        // Y-axis headroom (~12%+)
        let yDomain = DeltaChartLogic.playCountYDomain(for: last7)
        #expect(yDomain.lowerBound == 0)
        #expect(yDomain.upperBound >= 24.0 * 1.12)
    }

    @Test func chartLogicD3FormattingSkipsMissingSnapshotsAndPinsWithoutCost() throws {
        let calendar = Self.shanghaiCalendar
        let sessions = Self.makeMaimai15DaySessions()
        // Notice sessions[12] (Nov 13) has no snapshot; D3 activeSeries skips it.
        let last7 = DeltaChartLogic.filteredSessions(from: sessions, range: .recent7, calendar: calendar)
        let d3Series = DeltaChartLogic.activeSeries(from: last7, chartKind: .rating)
        #expect(d3Series.count == 6)
        #expect(d3Series.contains(where: { $0.day == 13 }) == false)

        // D3 idle readout: subtitle strictly "M月d日 → M月d日", Maimai integer formatting
        let d3Idle = DeltaChartLogic.readout(
            chartKind: .rating,
            range: .recent7,
            filteredSessions: last7,
            selectedSessionID: nil,
            isMaimai: true
        )
        #expect(d3Idle.primaryText == "15,840")
        #expect(d3Idle.deltaText == "+60")
        #expect(d3Idle.deltaTrend == .up)
        #expect(d3Idle.subtitleText == "11月9日 → 11月15日")
        #expect(d3Idle.subtitleText.contains("区间") == false)
        #expect(d3Idle.subtitleText.contains("15,780") == false)

        // Maimai integer vs Chunithm 2-decimal axis & value formatting (fixes hardcoded isChunithm bug)
        #expect(DeltaChartLogic.formatRatingValue(15840.0, isMaimai: true) == "15,840")
        #expect(DeltaChartLogic.formatRatingAxisValue(15840.4, isMaimai: true) == "15,840")
        #expect(DeltaChartLogic.formatRatingValue(16.48, isMaimai: false) == "16.48")
        #expect(DeltaChartLogic.formatRatingAxisValue(16.4, isMaimai: false) == "16.40")

        // Pinned D2 & D3 readouts contain NO cost ("¥") and preserve expected format
        let pinnedTarget = try #require(sessions.first(where: { $0.day == 10 }))
        let d2Pinned = DeltaChartLogic.readout(
            chartKind: .playCount,
            range: .all,
            filteredSessions: sessions,
            selectedSessionID: pinnedTarget.id,
            isMaimai: true
        )
        #expect(d2Pinned.isPinned == true)
        #expect(d2Pinned.primaryText == "\(pinnedTarget.playCount) 首")
        #expect(d2Pinned.deltaText == "+10")
        #expect(d2Pinned.subtitleText == "\(pinnedTarget.dateText) \(pinnedTarget.weekdayText) · 时长 \(pinnedTarget.durationText)")
        #expect(d2Pinned.subtitleText.contains("¥") == false)
        #expect(d2Pinned.jumpSession?.id == pinnedTarget.id)

        let d3Pinned = DeltaChartLogic.readout(
            chartKind: .rating,
            range: .all,
            filteredSessions: sessions,
            selectedSessionID: pinnedTarget.id,
            isMaimai: true
        )
        #expect(d3Pinned.isPinned == true)
        #expect(d3Pinned.primaryText == "15,790")
        #expect(d3Pinned.deltaText == "+10")
        #expect(d3Pinned.subtitleText == "\(pinnedTarget.dateText) \(pinnedTarget.weekdayText) · \(pinnedTarget.playCountText) · \(pinnedTarget.durationText)")
        #expect(d3Pinned.subtitleText.contains("¥") == false)
        #expect(d3Pinned.jumpSession?.id == pinnedTarget.id)

        // Tapping same day toggles pin off; tapping another switches

        // Single-point D3 degradation
        let singleOnly = [sessions[0]]
        let d3Single = DeltaChartLogic.readout(
            chartKind: .rating,
            range: .all,
            filteredSessions: singleOnly,
            selectedSessionID: nil,
            isMaimai: true
        )
        #expect(d3Single.primaryText == "15,700")
        #expect(d3Single.deltaText == nil)
        #expect(d3Single.subtitleText == "仅 1 次记录（11月1日），继续传分生成趋势曲线")

        // Empty custom interval
        let emptyRange = DeltaChartRange.custom(
            start: Self.makeDate(2026, 1, 1),
            end: Self.makeDate(2026, 1, 5)
        )
        let emptyFiltered = DeltaChartLogic.filteredSessions(from: sessions, range: emptyRange, calendar: calendar)
        #expect(emptyFiltered.isEmpty)
        let emptyReadout = DeltaChartLogic.readout(
            chartKind: .playCount,
            range: emptyRange,
            filteredSessions: emptyFiltered,
            selectedSessionID: nil,
            isMaimai: true
        )
        #expect(emptyReadout.primaryText == "—")
        #expect(emptyReadout.subtitleText == "所选日期区间内无出勤记录")
    }

    // MARK: - 4. DeltaCalendarLogic

    @Test func calendarLogicMondayFirstGridShortBadgesNetGainAndBounds() throws {
        let calendar = Self.shanghaiCalendar
        #expect(DeltaCalendarLogic.weekdayHeaders == ["一", "二", "三", "四", "五", "六", "日"])

        // Maimai across Nov 2026 (Nov 1 is Sunday -> 6 leading blanks) and Dec 2026 (Dec 1 is Tuesday -> 1 leading blank)
        let nov1 = Self.makeTimestamp(2026, 11, 1, 14, 0)
        let nov15 = Self.makeTimestamp(2026, 11, 15, 14, 0) // no snapshot -> "•"
        let nov20 = Self.makeTimestamp(2026, 11, 20, 14, 0)
        let dec2 = Self.makeTimestamp(2026, 12, 2, 19, 30)   // +18
        let dec4 = Self.makeTimestamp(2026, 12, 4, 19, 15)   // -3
        let dec6 = Self.makeTimestamp(2026, 12, 6, 15, 10)   // ±0

        let maiRecords = CFQMaimaiDayRecords(
            recents: [
                Self.makeMaiRecent(timestamp: nov1),
                Self.makeMaiRecent(timestamp: nov15),
                Self.makeMaiRecent(timestamp: nov20),
                Self.makeMaiRecent(timestamp: dec2),
                Self.makeMaiRecent(timestamp: dec2 + 300),
                Self.makeMaiRecent(timestamp: dec4),
                Self.makeMaiRecent(timestamp: dec6),
            ],
            deltas: [
                Self.makeMaiPlayerInfo(timestamp: nov1, rating: 15700, playCount: 100),
                Self.makeMaiPlayerInfo(timestamp: nov20, rating: 15750, playCount: 110),
                Self.makeMaiPlayerInfo(timestamp: dec2 + 300, rating: 15768, playCount: 112),
                Self.makeMaiPlayerInfo(timestamp: dec4, rating: 15765, playCount: 113),
                Self.makeMaiPlayerInfo(timestamp: dec6, rating: 15765, playCount: 114),
            ],
            calendar: calendar
        )
        let maiSessions = DeltaRedesignLogic.maimaiSessions(from: maiRecords, calendar: calendar)

        let bounds = try #require(DeltaCalendarLogic.monthBounds(for: maiSessions))
        #expect(bounds.lowerBound == DeltaYearMonth(year: 2026, month: 11))
        #expect(bounds.upperBound == DeltaYearMonth(year: 2026, month: 12))

        // November 2026 grid
        let novMonth = DeltaCalendarLogic.makeMonth(
            for: DeltaYearMonth(year: 2026, month: 11),
            sessions: maiSessions,
            isMaimai: true,
            calendar: calendar
        )
        #expect(novMonth.titleText == "2026年11月")
        #expect(novMonth.canGoPrevious == false)
        #expect(novMonth.canGoNext == true)
        let novLeadAllEmpty = novMonth.cells.prefix(6).allSatisfy(\.isEmptySlot)
        #expect(novLeadAllEmpty)
        #expect(novMonth.cells.count == 6 + 30)

        let nov1Cell = try #require(novMonth.cells.first(where: { $0.day == 1 }))
        #expect(nov1Cell.deltaText == "首日")
        #expect(nov1Cell.trend == .flat)
        let nov15Cell = try #require(novMonth.cells.first(where: { $0.day == 15 }))
        #expect(nov15Cell.deltaText == "•")
        #expect(nov15Cell.trend == .flat)
        let nov20Cell = try #require(novMonth.cells.first(where: { $0.day == 20 }))
        #expect(nov20Cell.session?.hasSnapshot == true)
        #expect(nov20Cell.deltaText == "首日")
        #expect(nov20Cell.trend == .flat)

        // December 2026 grid
        let decMonth = DeltaCalendarLogic.makeMonth(
            for: DeltaYearMonth(year: 2026, month: 12),
            sessions: maiSessions,
            isMaimai: true,
            calendar: calendar
        )
        let decLeadAllEmpty = decMonth.cells.prefix(1).allSatisfy(\.isEmptySlot)
        #expect(decLeadAllEmpty)
        #expect(decMonth.cells.count == 1 + 31)
        #expect(decMonth.canGoPrevious == true)
        #expect(decMonth.canGoNext == false)
        #expect(decMonth.collapsedBadgeText == "12月 +15")
        #expect(decMonth.expandedBadgeText == "本月 +15")
        #expect(decMonth.footerSummaryText == "共 3 次 · 4 首")

        let dec2Cell = try #require(decMonth.cells.first(where: { $0.day == 2 }))
        #expect(dec2Cell.deltaText == "+18")
        #expect(dec2Cell.trend == .up)
        let dec4Cell = try #require(decMonth.cells.first(where: { $0.day == 4 }))
        #expect(dec4Cell.deltaText == "-3")
        #expect(dec4Cell.trend == .down)
        let dec6Cell = try #require(decMonth.cells.first(where: { $0.day == 6 }))
        #expect(dec6Cell.deltaText == "±0")
        #expect(dec6Cell.trend == .flat)
        let idleCell = try #require(decMonth.cells.first(where: { $0.day == 3 }))
        #expect(idleCell.isAttendanceDay == false)
        #expect(idleCell.deltaText == nil)

        // Chunithm short delta badges (+0.05 / -0.01) & year-boundary month stepping
        let c1 = Self.makeTimestamp(2025, 12, 30, 18, 0)
        let c2 = Self.makeTimestamp(2026, 1, 2, 18, 0)
        let c3 = Self.makeTimestamp(2026, 1, 5, 18, 0)
        let chuSessions = DeltaRedesignLogic.chunithmSessions(
            from: CFQChunithmDayRecords(
                recents: [
                    Self.makeChuRecent(timestamp: c1),
                    Self.makeChuRecent(timestamp: c2),
                    Self.makeChuRecent(timestamp: c3),
                ],
                deltas: [
                    Self.makeChuPlayerInfo(timestamp: c1, rating: 16.40, playCount: 10),
                    Self.makeChuPlayerInfo(timestamp: c2, rating: 16.45, playCount: 11),
                    Self.makeChuPlayerInfo(timestamp: c3, rating: 16.44, playCount: 12),
                ],
                calendar: calendar
            ),
            calendar: calendar
        )
        let chuBounds = try #require(DeltaCalendarLogic.monthBounds(for: chuSessions))
        #expect(DeltaCalendarLogic.steppedMonth(from: DeltaYearMonth(year: 2026, month: 1), by: -1, within: chuBounds) == DeltaYearMonth(year: 2025, month: 12))
        #expect(DeltaCalendarLogic.steppedMonth(from: DeltaYearMonth(year: 2025, month: 12), by: -1, within: chuBounds) == DeltaYearMonth(year: 2025, month: 12))
        #expect(DeltaCalendarLogic.steppedMonth(from: DeltaYearMonth(year: 2025, month: 12), by: 1, within: chuBounds) == DeltaYearMonth(year: 2026, month: 1))

        let janMonth = DeltaCalendarLogic.makeMonth(
            for: DeltaYearMonth(year: 2026, month: 1),
            sessions: chuSessions,
            isMaimai: false,
            calendar: calendar
        )
        #expect(janMonth.collapsedBadgeText == "1月 +0.04")
        #expect(janMonth.expandedBadgeText == "本月 +0.04")
        #expect(janMonth.cells.first(where: { $0.day == 2 })?.deltaText == "+0.05")
        #expect(janMonth.cells.first(where: { $0.day == 5 })?.deltaText == "-0.01")
    }

    // MARK: - 5. DeltaMonthGroup

    @Test func monthGroupSortsDescendingAndFiltersOnlyGain() throws {
        let calendar = Self.shanghaiCalendar
        let d1 = Self.makeTimestamp(2025, 12, 20, 14, 0) // first -> flat
        let d2 = Self.makeTimestamp(2025, 12, 28, 14, 0) // +10 -> up
        let d3 = Self.makeTimestamp(2026, 1, 3, 14, 0)   // -4 -> down
        let d4 = Self.makeTimestamp(2026, 1, 9, 14, 0)   // +22 -> up

        let sessions = DeltaRedesignLogic.maimaiSessions(
            from: CFQMaimaiDayRecords(
                recents: [
                    Self.makeMaiRecent(timestamp: d1),
                    Self.makeMaiRecent(timestamp: d2),
                    Self.makeMaiRecent(timestamp: d3),
                    Self.makeMaiRecent(timestamp: d4),
                ],
                deltas: [
                    Self.makeMaiPlayerInfo(timestamp: d1, rating: 15700, playCount: 100),
                    Self.makeMaiPlayerInfo(timestamp: d2, rating: 15710, playCount: 101),
                    Self.makeMaiPlayerInfo(timestamp: d3, rating: 15706, playCount: 102),
                    Self.makeMaiPlayerInfo(timestamp: d4, rating: 15728, playCount: 103),
                ],
                calendar: calendar
            ),
            calendar: calendar
        )

        let allGroups = DeltaMonthGroup.build(from: sessions, onlyGain: false)
        try #require(allGroups.count == 2)
        #expect(allGroups[0].titleText == "2026年1月")
        #expect(allGroups[0].countText == "共 2 次")
        #expect(allGroups[0].items.map(\.day) == [9, 3])

        #expect(allGroups[1].titleText == "2025年12月")
        #expect(allGroups[1].countText == "共 2 次")
        #expect(allGroups[1].items.map(\.day) == [28, 20])

        let gainGroups = DeltaMonthGroup.build(from: sessions, onlyGain: true)
        try #require(gainGroups.count == 2)
        #expect(gainGroups[0].countText == "共 1 次")
        #expect(gainGroups[0].items.map(\.day) == [9])
        #expect(gainGroups[1].countText == "共 1 次")
        #expect(gainGroups[1].items.map(\.day) == [28])

        // Dropping months with zero gain days
        let noGainInJan = DeltaMonthGroup.build(from: Array(sessions.prefix(3)), onlyGain: true)
        #expect(noGainInJan.map(\.titleText) == ["2025年12月"])
    }

    // MARK: - 6. DeltaDayBreakdownLogic

    @Test(arguments: [
        (100.5000, "SSS+"),
        (100.4999, "SSS"),
        (100.0000, "SSS"),
        (99.9999, "SS+"),
        (99.5000, "SS+"),
        (99.0000, "SS"),
        (98.0000, "S+"),
        (97.0000, "S"),
        (96.9999, "其他"),
    ])
    func maimaiGradeThresholdsMatchSpec(pair: (score: Double, expected: String)) {
        #expect(DeltaDayBreakdownLogic.gradeLabel(forMaimaiAchievements: pair.score) == pair.expected)
    }

    @Test(arguments: [
        (1_009_000, "SSS+"),
        (1_008_999, "SSS"),
        (1_007_500, "SSS"),
        (1_005_000, "SS+"),
        (1_000_000, "SS"),
        (990_000, "S+"),
        (975_000, "S"),
        (974_999, "其他"),
    ])
    func chunithmGradeThresholdsMatchSpec(pair: (score: Int, expected: String)) {
        #expect(DeltaDayBreakdownLogic.gradeLabel(forChunithmScore: pair.score) == pair.expected)
    }

    @Test func dayBreakdownBucketsAndAchievementBadgesCoverBothGames() throws {
        let baseTs = Self.makeTimestamp(2026, 12, 7, 18, 0)
        let maiEntries = [
            Self.makeMaiRecent(timestamp: baseTs + 0, achievements: 100.8400, newRecord: true, judgeStatus: "applus", syncStatus: "fdxp"),
            Self.makeMaiRecent(timestamp: baseTs + 60, achievements: 100.2000, newRecord: false, judgeStatus: "ap", syncStatus: "fdx"),
            Self.makeMaiRecent(timestamp: baseTs + 120, achievements: 99.6000, newRecord: true, judgeStatus: "fcp", syncStatus: "fsplus"),
            Self.makeMaiRecent(timestamp: baseTs + 180, achievements: 99.1000, newRecord: false, judgeStatus: "fc", syncStatus: "fs"),
            Self.makeMaiRecent(timestamp: baseTs + 240, achievements: 98.2000, newRecord: false, judgeStatus: "none", syncStatus: "sync"),
            Self.makeMaiRecent(timestamp: baseTs + 300, achievements: 97.4000, newRecord: false, judgeStatus: "dummy", syncStatus: "none"),
            Self.makeMaiRecent(timestamp: baseTs + 360, achievements: 95.0000, newRecord: false, judgeStatus: "", syncStatus: "dummy"),
        ]

        let maiBreakdown = DeltaDayBreakdownLogic.maimaiBreakdown(from: maiEntries)
        #expect(maiBreakdown.totalCount == 7)
        #expect(maiBreakdown.allBuckets.map(\.grade) == ["SSS+", "SSS", "SS+", "SS", "S+", "S", "其他"])
        #expect(maiBreakdown.allBuckets.map(\.count) == [1, 1, 1, 1, 1, 1, 1])
        #expect(maiBreakdown.newCount == 2)
        #expect(maiBreakdown.apOrAjCount == 2)
        #expect(maiBreakdown.fcCount == 2)
        // SYNC / none / dummy must NOT count toward fsOrFdxCount
        #expect(maiBreakdown.fsOrFdxCount == 4)
        #expect(maiBreakdown.achievementBadges.map(\.text) == ["NEW ×2", "AP ×2", "FC ×2", "FS/FDX ×4"])
        #expect(maiBreakdown.summaryText(highlightedGrade: nil) == "共 7 首")
        #expect(maiBreakdown.summaryText(highlightedGrade: "SSS+") == "SSS+ · 1 首 (14.3%)")

        let chuEntries = [
            Self.makeChuRecent(timestamp: baseTs + 0, score: 1_009_500, newRecord: true, judgeStatus: "alljusticecritical"),
            Self.makeChuRecent(timestamp: baseTs + 60, score: 1_008_000, newRecord: false, judgeStatus: "alljustice"),
            Self.makeChuRecent(timestamp: baseTs + 120, score: 1_006_000, newRecord: false, judgeStatus: "fullcombo"),
            Self.makeChuRecent(timestamp: baseTs + 180, score: 995_000, newRecord: false, judgeStatus: ""),
        ]
        let chuBreakdown = DeltaDayBreakdownLogic.chunithmBreakdown(from: chuEntries)
        #expect(chuBreakdown.totalCount == 4)
        #expect(chuBreakdown.nonZeroBuckets.map(\.grade) == ["SSS+", "SSS", "SS+", "S+"])
        #expect(chuBreakdown.newCount == 1)
        #expect(chuBreakdown.apOrAjCount == 2)
        #expect(chuBreakdown.fcCount == 1)
        #expect(chuBreakdown.fsOrFdxCount == 0)
        #expect(chuBreakdown.achievementBadges.map(\.text) == ["NEW ×1", "AJ ×2", "FC ×1"])

        let emptyBreakdown = DeltaDayBreakdownLogic.maimaiBreakdown(from: [])
        #expect(emptyBreakdown.totalCount == 0)
        #expect(emptyBreakdown.nonZeroBuckets.isEmpty)
        #expect(emptyBreakdown.achievementBadges.isEmpty)
        #expect(emptyBreakdown.summaryText(highlightedGrade: "SSS+") == "共 0 首")
    }

    // MARK: - 7. DeltaPlayListLogic

    @Test func playListSearchFilterFSFDXAndSortWorkAcrossBothGames() throws {
        let calendar = Self.shanghaiCalendar
        let baseTs = Self.makeTimestamp(2026, 12, 7, 18, 40)

        let songA = Self.makeMaiSong(musicId: 1001, title: "系ぎて", artist: "rintaro soma", type: "DX")
        let songB = Self.makeMaiSong(musicId: 1002, title: "夜明けのシグナル", artist: "Lumina", type: "SD")
        let songC = Self.makeMaiSong(musicId: 1003, title: "Latent Kingdom", artist: "laur vs 削除", type: "DX")
        let songAStd = Self.makeMaiSong(musicId: 1004, title: "系ぎて", artist: "rintaro soma", type: "SD")

        let e1 = Self.makeMaiRecent(
            timestamp: baseTs + 0, musicId: 1001, achievements: 100.8400, newRecord: true,
            judgeStatus: "ap", syncStatus: "fs", song: songA
        )
        let e2 = Self.makeMaiRecent(
            timestamp: baseTs + 240, musicId: 1002, achievements: 99.6000, newRecord: false,
            judgeStatus: "fcplus", syncStatus: "fsplus", song: songB
        )
        let e3 = Self.makeMaiRecent(
            timestamp: baseTs + 480, musicId: 1003, achievements: 100.2000, newRecord: true,
            judgeStatus: "", syncStatus: "fdx", song: songC
        )
        let e4 = Self.makeMaiRecent(
            timestamp: baseTs + 720, musicId: 1004, type: "SD", achievements: 98.5000, newRecord: false,
            judgeStatus: "fc", syncStatus: "fdxp", song: songAStd
        )
        let e5 = Self.makeMaiRecent(
            timestamp: baseTs + 960, musicId: 1005, achievements: 97.5000, newRecord: false,
            judgeStatus: "none", syncStatus: "sync", song: nil
        )
        let e6 = Self.makeMaiRecent(
            timestamp: baseTs + 1200, musicId: 1006, achievements: 96.2000, newRecord: false,
            judgeStatus: "", syncStatus: "none", song: nil
        )

        let allEntries = [e1, e2, e3, e4, e5, e6]

        // Search by title, artist, and #musicId
        #expect(DeltaPlayListLogic.maimaiEntries(from: allEntries, query: "系ぎて").map(\.musicId) == [1004, 1001])
        #expect(DeltaPlayListLogic.maimaiEntries(from: allEntries, query: "lumina").map(\.musicId) == [1002])
        #expect(DeltaPlayListLogic.maimaiEntries(from: allEntries, query: "#1005").map(\.musicId) == [1005])
        #expect(DeltaPlayListLogic.maimaiEntries(from: allEntries, query: "1003").map(\.musicId) == [1003])

        // Filters
        #expect(DeltaPlayListLogic.maimaiEntries(from: allEntries, filter: .newRecord).map(\.musicId) == [1003, 1001])
        #expect(DeltaPlayListLogic.maimaiEntries(from: allEntries, filter: .fcOrBetter).map(\.musicId) == [1004, 1002, 1001])
        // FS / FDX strictly hits FS, FS+, FDX, FDX+ and excludes SYNC / none / empty
        #expect(DeltaPlayListLogic.maimaiEntries(from: allEntries, filter: .fsOrBetter).map(\.musicId) == [1004, 1003, 1002, 1001])
        #expect(DeltaPlayListLogic.maimaiEntries(from: allEntries, filter: .grade("SSS+")).map(\.musicId) == [1001])

        // Sorting
        #expect(DeltaPlayListLogic.maimaiEntries(from: allEntries, sort: .timeDesc).map(\.musicId) == [1006, 1005, 1004, 1003, 1002, 1001])
        #expect(DeltaPlayListLogic.maimaiEntries(from: allEntries, sort: .timeAsc).map(\.musicId) == [1001, 1002, 1003, 1004, 1005, 1006])
        #expect(DeltaPlayListLogic.maimaiEntries(from: allEntries, sort: .scoreDesc).map(\.musicId) == [1001, 1003, 1002, 1004, 1005, 1006])

        // Chips for Maimai (with temporary grade chip inserted after 全部)
        let maiChips = DeltaPlayListLogic.maimaiChips(for: allEntries, activeFilter: .grade("SSS+"))
        #expect(maiChips.map(\.label) == ["全部 6", "评级 SSS+ · 1", "新纪录 2", "FC / AP 3", "FS / FDX 4"])

        // Row items reuse RecentPlayLogic (duplicate DX badge)
        let dupTitles = RecentPlayLogic.duplicateMaimaiTitles(in: [songA, songB, songC, songAStd])
        let rowItems = DeltaPlayListLogic.maimaiRowItems(from: [e1, e4], duplicateTitles: dupTitles, calendar: calendar)
        try #require(rowItems.count == 2)
        #expect(rowItems[0].showDuplicateDXBadge == true)
        #expect(rowItems[1].showDuplicateDXBadge == false)

        // Chunithm chips exclude FS / FDX and support S+ / SS+ grade filtering
        let chuSong = Self.makeChuSong(musicId: 801, title: "Titania", artist: "xi")
        let chuEntries = [
            Self.makeChuRecent(timestamp: baseTs + 0, musicId: 801, score: 1_009_200, newRecord: true, judgeStatus: "alljustice", song: chuSong),
            Self.makeChuRecent(timestamp: baseTs + 240, musicId: 802, score: 995_000, newRecord: false, judgeStatus: "fullcombo", song: nil),
        ]
        #expect(DeltaPlayListLogic.chunithmEntries(from: chuEntries, query: "xi").map(\.musicId) == [801])
        #expect(DeltaPlayListLogic.chunithmEntries(from: chuEntries, query: "#802").map(\.musicId) == [802])
        #expect(DeltaPlayListLogic.chunithmEntries(from: chuEntries, filter: .fcOrBetter).map(\.musicId) == [802, 801])
        #expect(DeltaPlayListLogic.chunithmEntries(from: chuEntries, filter: .grade("S+")).map(\.musicId) == [802])
        #expect(DeltaPlayListLogic.chunithmEntries(from: chuEntries, filter: .fsOrBetter).isEmpty)

        let chuChips = DeltaPlayListLogic.chunithmChips(for: chuEntries, activeFilter: .all)
        #expect(chuChips.map(\.label) == ["全部 2", "新纪录 1", "FC / AJ 2"])

        let chuRowItems = DeltaPlayListLogic.chunithmRowItems(from: chuEntries, calendar: calendar)
        #expect(chuRowItems.count == 2)
        #expect(DeltaPlayListLogic.navigationTitle(for: Self.makeDate(2026, 12, 7), calendar: calendar) == "12月7日 游玩")
    }

    @Test func toggledSelectionTogglesAndValidates() {
        let keys: Set<String> = ["2026-12-01", "2026-12-02"]
        #expect(DeltaChartLogic.toggledSelection(current: nil, tapped: "2026-12-01", validKeys: keys) == "2026-12-01")
        #expect(DeltaChartLogic.toggledSelection(current: "2026-12-01", tapped: "2026-12-01", validKeys: keys) == nil)
        #expect(DeltaChartLogic.toggledSelection(current: "2026-12-01", tapped: "2026-12-02", validKeys: keys) == "2026-12-02")
        #expect(DeltaChartLogic.toggledSelection(current: "2026-12-01", tapped: "2026-11-30", validKeys: keys) == nil)
        #expect(DeltaChartLogic.toggledSelection(current: "2026-12-01", tapped: nil, validKeys: keys) == nil)
    }

    @Test func xDomainKeepsOrderAndDedupes() {
        #expect(DeltaChartLogic.xDomain(keys: ["b", "a", "c"]) == ["b", "a", "c"])
        #expect(DeltaChartLogic.xDomain(keys: ["b", "a", "b", "c", "a"]) == ["b", "a", "c"])
        #expect(DeltaChartLogic.xDomain(keys: []) == [])
    }

    @Test func dragSelectionClampsToEdges() {
        let keys = ["a", "b", "c"]
        #expect(DeltaChartLogic.dragSelection(tapped: "b", keys: keys, locationX: 50, plotMinX: 10, plotMaxX: 100) == "b")
        #expect(DeltaChartLogic.dragSelection(tapped: nil, keys: keys, locationX: 5, plotMinX: 10, plotMaxX: 100) == "a")
        #expect(DeltaChartLogic.dragSelection(tapped: nil, keys: keys, locationX: 120, plotMinX: 10, plotMaxX: 100) == "c")
        // tapped is not a valid key and location is inside: no change signal
        #expect(DeltaChartLogic.dragSelection(tapped: nil, keys: keys, locationX: 50, plotMinX: 10, plotMaxX: 100) == nil)
        #expect(DeltaChartLogic.dragSelection(tapped: "zzz", keys: keys, locationX: 50, plotMinX: 10, plotMaxX: 100) == nil)
        #expect(DeltaChartLogic.dragSelection(tapped: "b", keys: [], locationX: 50, plotMinX: 10, plotMaxX: 100) == nil)
        #expect(DeltaChartLogic.dragSelection(tapped: nil, keys: [], locationX: 5, plotMinX: 10, plotMaxX: 100) == nil)
    }

    @Test func selectedDayKeyOutsideNewRangeResolvesToNil() throws {
        let calendar = Self.shanghaiCalendar
        let sessions = Self.makeMaimai15DaySessions()
        let oldest = try #require(sessions.first)
        let recent7 = DeltaChartLogic.filteredSessions(from: sessions, range: .recent7, calendar: calendar)
        let keys = Set(recent7.map(\.dayKey))
        #expect(!keys.contains(oldest.dayKey))
        #expect(DeltaChartLogic.toggledSelection(current: nil, tapped: oldest.dayKey, validKeys: keys) == nil)
        #expect(DeltaChartLogic.validSelection(current: oldest.id, validIDs: recent7.map(\.id)) == nil)
    }

    @Test func validSelectionClearsWhenOutsideNewRange() throws {
        let calendar = Self.shanghaiCalendar
        let sessions = Self.makeMaimai15DaySessions()
        func ids(_ range: DeltaChartRange) -> [Date] {
            DeltaChartLogic.filteredSessions(from: sessions, range: range, calendar: calendar).map(\.id)
        }
        let recent = try #require(sessions.last)
        let oldest = try #require(sessions.first)
        // 7次 -> 全部: retained
        #expect(DeltaChartLogic.validSelection(current: recent.id, validIDs: ids(.all)) == recent.id)
        // 全部 -> 7次: old selection cleared
        #expect(DeltaChartLogic.validSelection(current: oldest.id, validIDs: ids(.recent7)) == nil)
        // -> custom range excluding selection
        let custom = DeltaChartRange.custom(start: recent.date, end: recent.date)
        #expect(DeltaChartLogic.validSelection(current: oldest.id, validIDs: ids(custom)) == nil)
        #expect(DeltaChartLogic.validSelection(current: nil, validIDs: ids(.all)) == nil)
    }

    @Test func customRangeLabelFormatsSameAndCrossYear() {
        let calendar = Self.shanghaiCalendar
        #expect(DeltaChartLogic.customRangeLabel(start: Self.makeDate(2026, 11, 2), end: Self.makeDate(2026, 12, 4), calendar: calendar) == "11/2–12/4")
        #expect(DeltaChartLogic.customRangeLabel(start: Self.makeDate(2025, 11, 2), end: Self.makeDate(2026, 1, 4), calendar: calendar) == "2025/11/2–2026/1/4")
    }
}
