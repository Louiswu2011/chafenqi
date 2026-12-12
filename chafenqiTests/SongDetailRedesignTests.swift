//
//  SongDetailRedesignTests.swift
//  chafenqiTests
//

import XCTest
import SwiftUI
@testable import chafenqi

final class SongDetailRedesignTests: XCTestCase {

    // MARK: - 1. SongGameTheme

    func testGameThemePrimaryHexAndColors() {
        XCTAssertEqual(SongGameTheme.maimai.primaryHex(for: .light), 0x2F7CF6)
        XCTAssertEqual(SongGameTheme.maimai.primaryHex(for: .dark), 0x4DA3FF)
        XCTAssertEqual(SongGameTheme.chunithm.primaryHex(for: .light), 0xC98600)
        XCTAssertEqual(SongGameTheme.chunithm.primaryHex(for: .dark), 0xF5B82E)
    }

    func testDifficultyTextContrastAndSolidForeground() {
        for levelIndex in 0...4 {
            let lightText = SongGameTheme.maimai.difficultyTextRGB(for: levelIndex, colorScheme: .light)
            let darkText = SongGameTheme.maimai.difficultyTextRGB(for: levelIndex, colorScheme: .dark)
            XCTAssertLessThanOrEqual(lightText.hsb.brightness, 0.50, "Light mode difficulty text should be darkened for contrast (index \(levelIndex))")
            XCTAssertGreaterThanOrEqual(darkText.hsb.brightness, 0.80, "Dark mode difficulty text should be lightened for contrast (index \(levelIndex))")
        }

        // Maimai ADVANCED (index 1) has bright yellow fill -> dark text; others use white.
        XCTAssertEqual(SongGameTheme.maimai.difficultySolidForegroundRGB(for: 1), SongRGBColor(hex: 0x1C1C1E))
        XCTAssertEqual(SongGameTheme.maimai.difficultySolidForegroundRGB(for: 0), SongRGBColor.white)
        XCTAssertEqual(SongGameTheme.maimai.difficultySolidForegroundRGB(for: 2), SongRGBColor.white)
        XCTAssertEqual(SongGameTheme.maimai.difficultySolidForegroundRGB(for: 3), SongRGBColor.white)
        XCTAssertEqual(SongGameTheme.maimai.difficultySolidForegroundRGB(for: 4), SongRGBColor.white)

        // Chunithm WORLD'S END (index 5) must NOT be white so it remains visible on light surface.
        let weBase = SongGameTheme.chunithm.difficultyBaseRGB(for: 5)
        XCTAssertLessThan(weBase.hsb.brightness, 0.85)
    }

    // MARK: - 2. SongDifficultyOption & Default Selection

    func testMaimaiDifficultyOptionsFilteringAndFallback() {
        let info = MaimaiSongData.MaimaiSongBasicInfo(
            title: "Test", artist: "Artist", genre: "POPS", bpm: 180, version: 24000, isNew: false
        )
        let song = MaimaiSongData(
            musicId: 101,
            title: "Test",
            type: "DX",
            constants: [4.0, 7.5, 11.8, 0.0],
            level: ["4", "7+", "11+", "13+", "0"],
            charts: [
                .init(notes: [100, 10, 5, 0, 2], charter: "C0"),
                .init(notes: [150, 15, 10, 0, 4], charter: "C1")
            ],
            coverId: 101,
            basicInfo: info
        )

        let options = SongDifficultyOption.maimaiOptions(for: song)
        XCTAssertEqual(options.map(\.levelIndex), [0, 1, 2, 3])
        XCTAssertEqual(options.map(\.shortName), ["BAS", "ADV", "EXP", "MAS"])
        XCTAssertEqual(options[0].displayValue, "4.0")
        XCTAssertEqual(options[2].displayValue, "11.8")
        // Constant 0.0 falls back to level string.
        XCTAssertEqual(options[3].displayValue, "13+")
        // Missing chart metadata does not crash.
        XCTAssertEqual(options[3].charter, "")
    }

    func testChunithmDifficultyOptionsIncludesWorldsEndSafely() {
        let chart0 = ChunithmMusicData.Charts.Chart(enabled: true, constant: 4.0, level: "4", charter: "A")
        let chart1 = ChunithmMusicData.Charts.Chart(enabled: true, constant: 8.5, level: "8+", charter: "B")
        let chart2 = ChunithmMusicData.Charts.Chart(enabled: true, constant: 12.2, level: "12", charter: "C")
        let chart3 = ChunithmMusicData.Charts.Chart(enabled: true, constant: 14.3, level: "14", charter: "D")
        let chart4 = ChunithmMusicData.Charts.Chart(enabled: false, constant: 0.0, level: "", charter: nil)
        let weChart = ChunithmMusicData.Charts.WEChart(enabled: true, constant: 0.0, level: "", charter: "WE Charter", wetype: "狂", wediff: 4)
        let charts = ChunithmMusicData.Charts(basic: chart0, advanced: chart1, expert: chart2, master: chart3, ultima: chart4, worldsend: weChart)
        let song = ChunithmMusicData(musicID: 8001, title: "WE Song", artist: "Artist", genre: "ORIGINAL", bpm: 200, from: "NEW", charts: charts)

        let options = SongDifficultyOption.chunithmOptions(for: song)
        XCTAssertEqual(options.map(\.levelIndex), [0, 1, 2, 3, 5])
        XCTAssertEqual(options.map(\.shortName), ["BAS", "ADV", "EXP", "MAS", "WE"])
        XCTAssertEqual(options.last?.charter, "WE Charter")
        XCTAssertTrue(options.last?.displayValue.contains("狂") == true)

        let info = SongDifficultyOption.chunithmChartInfo(for: song, levelIndex: 5)
        XCTAssertEqual(info.charter, "WE Charter")
        let invalidInfo = SongDifficultyOption.chunithmChartInfo(for: song, levelIndex: 99)
        XCTAssertEqual(invalidInfo.constant, 0.0)
    }

    func testDefaultSelectedDifficultyStrategy() {
        let fullOptions = [0, 1, 2, 3, 4].map {
            SongDifficultyOption(levelIndex: $0, shortName: "S\($0)", fullName: "Full\($0)", levelString: "\($0)", constant: Double($0), charter: "")
        }
        // 1. Prefer highest played difficulty.
        XCTAssertEqual(SongDetailLogic.defaultSelectedDifficulty(options: fullOptions, playedLevelIndices: [1, 2]), 2)
        // 2. Ignore played indices that don't exist in options, fall back to MASTER (3).
        XCTAssertEqual(SongDetailLogic.defaultSelectedDifficulty(options: Array(fullOptions.prefix(4)), playedLevelIndices: [4]), 3)
        // 3. No played records -> prefer MASTER (3).
        XCTAssertEqual(SongDetailLogic.defaultSelectedDifficulty(options: fullOptions, playedLevelIndices: []), 3)
        // 4. No played records and no MASTER -> highest available.
        let noMaster = Array(fullOptions.prefix(3))
        XCTAssertEqual(SongDetailLogic.defaultSelectedDifficulty(options: noMaster, playedLevelIndices: []), 2)
        // 5. Empty options -> nil.
        XCTAssertNil(SongDetailLogic.defaultSelectedDifficulty(options: [], playedLevelIndices: [3]))
    }

    // MARK: - 3. MaimaiDXScoreSummary

    func testMaimaiDXScoreSummaryThresholdsAndZeroSafety() {
        XCTAssertNil(MaimaiDXScoreSummary(dxScore: 100, notes: []))
        XCTAssertNil(MaimaiDXScoreSummary(dxScore: 100, notes: [0, 0, 0, 0, 0]))

        let notes = [100, 0, 0, 0, 0] // maxScore = 300
        XCTAssertEqual(MaimaiDXScoreSummary(dxScore: 291, notes: notes)?.stars, 5)
        XCTAssertEqual(MaimaiDXScoreSummary(dxScore: 285, notes: notes)?.stars, 4)
        XCTAssertEqual(MaimaiDXScoreSummary(dxScore: 279, notes: notes)?.stars, 3)
        XCTAssertEqual(MaimaiDXScoreSummary(dxScore: 270, notes: notes)?.stars, 2)
        XCTAssertEqual(MaimaiDXScoreSummary(dxScore: 255, notes: notes)?.stars, 1)
        XCTAssertEqual(MaimaiDXScoreSummary(dxScore: 254, notes: notes)?.stars, 0)

        let exact = MaimaiDXScoreSummary(dxScore: 285, notes: notes)
        XCTAssertEqual(exact?.maxScore, 300)
        XCTAssertEqual(exact?.ratio ?? 0, 0.95, accuracy: 0.0001)
    }

    // MARK: - 4. SongStatsSummary

    func testSongStatsSummaryZeroDivisionAndRankLookup() {
        let empty = CFQMusicStat()
        let emptySummary = SongStatsSummary(stat: empty)
        XCTAssertNil(emptySummary.averageScore)
        XCTAssertEqual(emptySummary.rankSlices.count, 7)
        XCTAssertTrue(emptySummary.rankSlices.allSatisfy { $0.ratio == 0 && $0.count == 0 })

        var stat = CFQMusicStat()
        stat.totalPlayed = 10
        stat.totalScore = 995.0
        stat.ssspSplit = 2
        stat.sssSplit = 3
        stat.sspSplit = 1
        stat.ssSplit = 1
        stat.spSplit = 1
        stat.sSplit = 1
        stat.otherSplit = 1
        stat.highestScore = 100.85
        stat.highestPlayer = "top"

        let summary = SongStatsSummary(stat: stat)
        XCTAssertEqual(summary.averageScore ?? 0, 99.5, accuracy: 0.0001)
        XCTAssertEqual(summary.rankSlices.map(\.rank), ["SSS+", "SSS", "SS+", "SS", "S+", "S", "其他"])
        XCTAssertEqual(summary.rankSlices[0].ratio, 0.2, accuracy: 0.0001)
        XCTAssertEqual(summary.rankSlices[1].ratio, 0.3, accuracy: 0.0001)

        let found = SongStatsSummary.findUserRank(usernames: ["alice", "bob", "carol"], scores: [3, 2, 1], currentUsername: "bob")
        XCTAssertEqual(found?.index, 1)
        XCTAssertEqual(found?.rank, 2)
        XCTAssertNil(SongStatsSummary.findUserRank(usernames: ["alice", "bob"], scores: [2, 1], currentUsername: "dave"))
        XCTAssertNil(SongStatsSummary.findUserRank(usernames: ["alice"], scores: [1], currentUsername: ""))
    }

    // MARK: - 5. SongHistorySummary

    func testSongHistorySummaryEmptyAndSortedMetrics() {
        let empty = SongHistorySummary<UserMaimaiRecentScoreEntry>.maimai([])
        XCTAssertEqual(empty.playCount, 0)
        XCTAssertNil(empty.bestScore)
        XCTAssertNil(empty.recent5Average)
        XCTAssertTrue(empty.trendPoints.isEmpty)
        XCTAssertTrue(empty.recentPreview.isEmpty)

        func makeMai(ts: Int, score: Double) -> UserMaimaiRecentScoreEntry {
            UserMaimaiRecentScoreEntry(
                timestamp: ts, musicId: 1, difficulty: "Master", type: "DX",
                achievements: score, newRecord: false, dxScore: 2000,
                judgeStatus: "", syncStatus: "",
                noteTap: [], noteHold: [], noteSlide: [], noteTouch: [], noteBreak: [],
                maxCombo: "", maxSync: "", players: [], associatedSong: nil
            )
        }

        let entries = [
            makeMai(ts: 100, score: 97.0),
            makeMai(ts: 400, score: 100.5),
            makeMai(ts: 200, score: 98.0),
            makeMai(ts: 700, score: 100.0),
            makeMai(ts: 500, score: 99.0),
            makeMai(ts: 300, score: 98.5),
            makeMai(ts: 600, score: 99.5)
        ]

        let summary = SongHistorySummary.maimai(entries)
        XCTAssertEqual(summary.playCount, 7)
        XCTAssertEqual(summary.bestScore ?? 0, 100.5, accuracy: 0.0001)
        // Latest 5 timestamps: 700 (100.0), 600 (99.5), 500 (99.0), 400 (100.5), 300 (98.5) -> avg 99.5
        XCTAssertEqual(summary.recent5Average ?? 0, 99.5, accuracy: 0.0001)
        XCTAssertEqual(summary.trendPoints.map(\.timestamp), [100, 200, 300, 400, 500, 600, 700])
        XCTAssertEqual(summary.recentPreview.map(\.timestamp), [700, 600, 500])
    }

    // MARK: - 6. CoverColorPalette

    func testCoverColorPaletteClampsExtremeColors() {
        let white = CoverColorPalette(source: SongRGBColor(r: 1, g: 1, b: 1))
        XCTAssertTrue((0.38...0.62).contains(white.lightShadow.hsb.brightness))
        XCTAssertTrue((0.55...0.78).contains(white.darkShadow.hsb.brightness))

        let black = CoverColorPalette(source: SongRGBColor(r: 0, g: 0, b: 0))
        XCTAssertTrue((0.38...0.62).contains(black.lightShadow.hsb.brightness))
        XCTAssertTrue((0.55...0.78).contains(black.darkShadow.hsb.brightness))

        let neon = CoverColorPalette(source: SongRGBColor(r: 1, g: 0, b: 1))
        XCTAssertTrue((0.38...0.62).contains(neon.lightShadow.hsb.brightness))
        XCTAssertTrue((0.55...0.78).contains(neon.darkShadow.hsb.brightness))
        XCTAssertLessThanOrEqual(neon.lightAmbient.hsb.saturation, 0.85)
    }

    // MARK: - 7. Helper Utilities & Tolerance Safety

    func testBilibiliSearchURLAndSiblingSongAndSyncBadge() {
        let url = SongDetailLogic.bilibiliSearchURL(title: "曲名 #1 & +", difficultyLabel: "Master", isMaimai: true)
        XCTAssertNotNil(url)
        XCTAssertEqual(url?.scheme, "bilibili")
        XCTAssertEqual(url?.host, "search")
        let items = url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false)?.queryItems }
        XCTAssertEqual(items?.first(where: { $0.name == "keyword" })?.value, "曲名 #1 & + Master maimai")

        let info = MaimaiSongData.MaimaiSongBasicInfo(
            title: "SameTitle", artist: "A", genre: "G", bpm: 150, version: 1, isNew: false
        )
        let dxSong = MaimaiSongData(musicId: 10001, title: "SameTitle", type: "DX", constants: [], level: [], charts: [], coverId: 1, basicInfo: info)
        let sdSong = MaimaiSongData(musicId: 1, title: "SameTitle", type: "SD", constants: [], level: [], charts: [], coverId: 1, basicInfo: info)
        let other = MaimaiSongData(musicId: 2, title: "Other", type: "SD", constants: [], level: [], charts: [], coverId: 2, basicInfo: info)

        XCTAssertEqual(SongDetailLogic.siblingMaimaiSong(for: dxSong, in: [dxSong, sdSong, other])?.musicId, 1)
        XCTAssertNil(SongDetailLogic.siblingMaimaiSong(for: other, in: [dxSong, sdSong, other]))

        XCTAssertNil(SongDetailLogic.maimaiSyncBadgeText(from: ""))
        XCTAssertNil(SongDetailLogic.maimaiSyncBadgeText(from: "dummy"))
        XCTAssertNil(SongDetailLogic.maimaiSyncBadgeText(from: "Dummy"))
        XCTAssertNil(SongDetailLogic.maimaiSyncBadgeText(from: "none"))
        XCTAssertEqual(SongDetailLogic.maimaiSyncBadgeText(from: "sync"), "SYNC")
        XCTAssertEqual(SongDetailLogic.maimaiSyncBadgeText(from: "fs"), "FS")
        XCTAssertEqual(SongDetailLogic.maimaiSyncBadgeText(from: "fsp"), "FS+")
        XCTAssertEqual(SongDetailLogic.maimaiSyncBadgeText(from: "fsplus"), "FS+")
        XCTAssertEqual(SongDetailLogic.maimaiSyncBadgeText(from: "fdx"), "FDX")
        XCTAssertEqual(SongDetailLogic.maimaiSyncBadgeText(from: "fdxp"), "FDX+")
        XCTAssertEqual(SongDetailLogic.maimaiSyncBadgeText(from: "fdxplus"), "FDX+")
    }

    func testChartToleranceSummaryZeroSafety() {
        let emptyChart = MaimaiSongData.MaimaiSongChartData(notes: [], charter: "")
        XCTAssertNil(MaimaiChartToleranceSummary(chart: emptyChart, isDX: true))

        let zeroChart = MaimaiSongData.MaimaiSongChartData(notes: [0, 0, 0, 0, 0], charter: "")
        XCTAssertNil(MaimaiChartToleranceSummary(chart: zeroChart, isDX: false))

        let noBreakChart = MaimaiSongData.MaimaiSongChartData(notes: [100, 20, 10, 0, 0], charter: "Tester")
        let summary = MaimaiChartToleranceSummary(chart: noBreakChart, isDX: false)
        XCTAssertNotNil(summary)
        XCTAssertNil(summary?.breakToGreatRatio)
        XCTAssertTrue(summary?.lossUntilSSS.isFinite == true)

        let emptyChu = UserChunithmRecentScoreEntry(
            timestamp: 100, musicId: 1, difficulty: "Master", score: 1000000, newRecord: false,
            judgeCritical: 0, judgeJustice: 0, judgeAttack: 0, judgeMiss: 0,
            noteTap: "", noteHold: "", noteSlide: "", noteAir: "", noteFlick: "",
            rankIndex: 11, clearStatus: "clear", judgeStatus: "", chainStatus: "", associatedSong: nil
        )
        XCTAssertNil(ChunithmChartToleranceSummary(entry: emptyChu))

        let validChu = UserChunithmRecentScoreEntry(
            timestamp: 100, musicId: 1, difficulty: "Master", score: 1008500, newRecord: true,
            judgeCritical: 990, judgeJustice: 8, judgeAttack: 2, judgeMiss: 0,
            noteTap: "", noteHold: "", noteSlide: "", noteAir: "", noteFlick: "",
            rankIndex: 12, clearStatus: "clear", judgeStatus: "fullcombo", chainStatus: "fullchain", associatedSong: nil
        )
        let chuTolerance = ChunithmChartToleranceSummary(entry: validChu)
        XCTAssertEqual(chuTolerance?.totalCombo, 1000)
        XCTAssertEqual(chuTolerance?.justiceLoss ?? 0, 10.0, accuracy: 0.001)
        XCTAssertEqual(chuTolerance?.attackLoss ?? 0, 510.0, accuracy: 0.001)
    }

    func testChunithmHistoryAndBadgeFormatting() {
        func makeChu(ts: Int, score: Int) -> UserChunithmRecentScoreEntry {
            UserChunithmRecentScoreEntry(
                timestamp: ts, musicId: 1, difficulty: "Master", score: score, newRecord: false,
                judgeCritical: 900, judgeJustice: 10, judgeAttack: 0, judgeMiss: 0,
                noteTap: "", noteHold: "", noteSlide: "", noteAir: "", noteFlick: "",
                rankIndex: 11, clearStatus: "clear", judgeStatus: "", chainStatus: "", associatedSong: nil
            )
        }
        let summary = SongHistorySummary.chunithm([
            makeChu(ts: 300, score: 1008500),
            makeChu(ts: 100, score: 1005000),
            makeChu(ts: 200, score: 1007500)
        ])
        XCTAssertEqual(summary.playCount, 3)
        XCTAssertEqual(summary.bestScore ?? 0, 1008500, accuracy: 0.1)
        XCTAssertEqual(summary.trendPoints.map(\.timestamp), [100, 200, 300])
        XCTAssertEqual(summary.recentPreview.map(\.timestamp), [300, 200, 100])

        XCTAssertEqual(SongDetailLogic.formatChunithmScore(1008450), "1,008,450")
        XCTAssertEqual(SongDetailLogic.formatMaimaiScore(100.29), "100.2900%")
        XCTAssertEqual(SongDetailLogic.maimaiJudgeBadgeText(from: "fcp"), "FC+")
        XCTAssertEqual(SongDetailLogic.maimaiJudgeBadgeText(from: "app"), "AP+")
        XCTAssertEqual(SongDetailLogic.chunithmJudgeBadgeText(from: "alljustice"), "ALL JUSTICE")
        XCTAssertEqual(SongDetailLogic.chunithmJudgeBadgeText(from: "fullcombo", compact: true), "FC")
        XCTAssertEqual(SongDetailLogic.chunithmChainBadgeText(from: "fullchain2"), "FULL CHAIN+")
        XCTAssertEqual(SongDetailLogic.chunithmClearBadgeText(from: "clear"), "CLEAR")
        XCTAssertNil(SongDetailLogic.chunithmClearBadgeText(from: "notclear"))
    }

    // MARK: - Stats pager back gesture

    func testShouldReturnFromStatsAllowsLeftEdgeSwipe() {
        XCTAssertTrue(SongDetailLogic.shouldReturnFromStats(startX: 10, translation: CGSize(width: 80, height: 10)))
        XCTAssertFalse(SongDetailLogic.shouldReturnFromStats(startX: 40, translation: CGSize(width: 80, height: 10)))
        XCTAssertFalse(SongDetailLogic.shouldReturnFromStats(startX: 10, translation: CGSize(width: 80, height: 90)))
        XCTAssertFalse(SongDetailLogic.shouldReturnFromStats(startX: 10, translation: CGSize(width: 30, height: 0)))
    }

    // MARK: - Stats panel height

    func testStatsPanelHeight() {
        XCTAssertEqual(SongDetailLogic.statsPanelHeight(containerHeight: 800, headerHeight: 120), 680)
        XCTAssertEqual(SongDetailLogic.statsPanelHeight(containerHeight: 400, headerHeight: 300), 320)
        XCTAssertEqual(SongDetailLogic.statsPanelHeight(containerHeight: .nan, headerHeight: 100), 320)
        XCTAssertEqual(SongDetailLogic.statsPanelHeight(containerHeight: 800, headerHeight: .infinity), 320)
        XCTAssertEqual(SongDetailLogic.statsPanelHeight(containerHeight: 800, headerHeight: -50), 800)
        XCTAssertEqual(SongDetailLogic.statsPanelHeight(containerHeight: -10, headerHeight: 0), 320)
    }

    // MARK: - Stats load state

    func testLoadStateFromError() {
        XCTAssertEqual(SongStatsLoadState.from(error: URLError(.notConnectedToInternet)), .failed)
        XCTAssertEqual(SongStatsLoadState.from(error: URLError(.timedOut)), .failed)
        XCTAssertEqual(SongStatsLoadState.from(error: CFQServerError.ServerDatabaseError), .failed)
        XCTAssertNil(SongStatsLoadState.from(error: CancellationError()))
        XCTAssertNil(SongStatsLoadState.from(error: URLError(.cancelled)))
    }

    func testLoadStateFlags() {
        XCTAssertTrue(SongStatsLoadState.loading.isLoading)
        XCTAssertFalse(SongStatsLoadState.loaded.isLoading)
        XCTAssertFalse(SongStatsLoadState.failed.isLoading)
    }

    // MARK: - SR9 history best uses known best

    private func makeMaiRecent(ts: Int, score: Double) -> UserMaimaiRecentScoreEntry {
        UserMaimaiRecentScoreEntry(
            timestamp: ts, musicId: 1, difficulty: "Master", type: "DX",
            achievements: score, newRecord: false, dxScore: 2000,
            judgeStatus: "", syncStatus: "",
            noteTap: [], noteHold: [], noteSlide: [], noteTouch: [], noteBreak: [],
            maxCombo: "", maxSync: "", players: [], associatedSong: nil
        )
    }

    func testHistoryBestOnlyRecent() {
        let s = SongHistorySummary.maimai([makeMaiRecent(ts: 1, score: 98), makeMaiRecent(ts: 2, score: 99)])
        XCTAssertEqual(s.bestScore, 99)
    }

    func testHistoryBestOnlyKnownBest() {
        let s = SongHistorySummary.maimai([], knownBest: 100.5)
        XCTAssertEqual(s.bestScore, 100.5)
    }

    func testHistoryBestKnownHigherAndLower() {
        let recs = [makeMaiRecent(ts: 1, score: 98), makeMaiRecent(ts: 2, score: 99)]
        XCTAssertEqual(SongHistorySummary.maimai(recs, knownBest: 100.2).bestScore, 100.2)
        XCTAssertEqual(SongHistorySummary.maimai(recs, knownBest: 90).bestScore, 99)
    }

    func testHistoryBestBothEmpty() {
        XCTAssertNil(SongHistorySummary<UserMaimaiRecentScoreEntry>.maimai([]).bestScore)
    }

    // MARK: - SR10 competition ranking

    func testCompetitionRanks() {
        XCTAssertEqual(SongStatsSummary.competitionRanks(scores: []), [])
        XCTAssertEqual(SongStatsSummary.competitionRanks(scores: [5, 4, 3]), [1, 2, 3])
        XCTAssertEqual(SongStatsSummary.competitionRanks(scores: [5, 5, 3]), [1, 1, 3])
        XCTAssertEqual(SongStatsSummary.competitionRanks(scores: [5, 4, 4, 2]), [1, 2, 2, 4])
        XCTAssertEqual(SongStatsSummary.competitionRanks(scores: [7, 7, 7]), [1, 1, 1])
    }

    func testFindUserRankWithTies() {
        let r = SongStatsSummary.findUserRank(
            usernames: ["a", "b", "c", "d"], scores: [9, 8, 8, 5], currentUsername: "c"
        )
        XCTAssertEqual(r?.index, 2)
        XCTAssertEqual(r?.rank, 2)
    }

    // MARK: - SR3 load presentation

    func testLoadPresentationResolve() {
        // Failure always wins (no stale content under a failed state), unless cached for this key.
        XCTAssertEqual(SongStatsLoadPresentation.resolve(hasCache: false, hasPreviousContent: true, state: .failed), .failed)
        XCTAssertEqual(SongStatsLoadPresentation.resolve(hasCache: true, hasPreviousContent: false, state: .failed), .content)
        // Cache hit never spins.
        XCTAssertEqual(SongStatsLoadPresentation.resolve(hasCache: true, hasPreviousContent: true, state: .loading), .content)
        // First entry: full-page spinner.
        XCTAssertEqual(SongStatsLoadPresentation.resolve(hasCache: false, hasPreviousContent: false, state: .loading), .fullPageLoading)
        // Switching difficulty: keep old content dimmed.
        XCTAssertEqual(SongStatsLoadPresentation.resolve(hasCache: false, hasPreviousContent: true, state: .loading), .refreshing)
        XCTAssertEqual(SongStatsLoadPresentation.resolve(hasCache: false, hasPreviousContent: false, state: .loaded), .content)
    }

    // MARK: - SR15 medal contrast

    func testContrastRatioBasics() {
        XCTAssertEqual(SongRGBColor.white.contrastRatio(with: SongRGBColor(hex: 0x000000)), 21, accuracy: 0.01)
        XCTAssertEqual(SongRGBColor.white.contrastRatio(with: .white), 1, accuracy: 0.001)
    }

    func testMedalColorsMeetContrast() {
        for rank in 1...3 {
            let style = try? XCTUnwrap(SongRankMedalStyle.style(for: rank))
            XCTAssertNotNil(style)
            guard let style else { continue }
            XCTAssertGreaterThanOrEqual(style.foreground.contrastRatio(with: style.background), 4.5, "rank \(rank)")
        }
        XCTAssertNil(SongRankMedalStyle.style(for: 4))
    }

    // MARK: - SR16 distribution palette

    func testDistributionPaletteIsOrderedAndDistinguishable() {
        for theme in [SongGameTheme.maimai, .chunithm] {
            for scheme in [ColorScheme.light, .dark] {
                let colors = (0..<6).map { SongRankDistributionPalette.rgb(index: $0, theme: theme, colorScheme: scheme) }
                for i in 1..<colors.count {
                    XCTAssertGreaterThanOrEqual(
                        colors[i].relativeLuminance - colors[i - 1].relativeLuminance, 0.04,
                        "adjacent steps must be distinguishable (\(theme), \(scheme), \(i))"
                    )
                }
            }
        }
    }
}
