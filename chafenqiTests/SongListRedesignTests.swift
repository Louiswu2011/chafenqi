//
//  SongListRedesignTests.swift
//  chafenqiTests
//
//  Unit tests for pure song list redesign logic (`SongListLogic`).
//

import XCTest
@testable import chafenqi

final class SongListRedesignTests: XCTestCase {

    // MARK: - Helpers

    private func makeMaiSong(
        musicId: Int = 101,
        title: String = "Test Song",
        type: String = "DX",
        genre: String = "POPS",
        bpm: Int = 180,
        level: [String] = ["4", "7+", "11+", "13+", "14+"],
        constants: [Double] = [4.0, 7.5, 11.8, 13.8, 14.5]
    ) -> MaimaiSongData {
        MaimaiSongData(
            musicId: musicId,
            title: title,
            type: type,
            constants: constants,
            level: level,
            charts: [],
            coverId: musicId,
            basicInfo: .init(
                title: title,
                artist: "Artist",
                genre: genre,
                bpm: bpm,
                version: 24000,
                isNew: false
            )
        )
    }

    private func makeChuSong(
        musicId: Int = 10,
        title: String = "Chu Song",
        genre: String = "ORIGINAL",
        from: String = "NEW",
        levels: [String] = ["3", "7+", "11", "13+", "14+"],
        constants: [Double] = [3.0, 7.7, 11.2, 13.9, 14.8],
        ultimaEnabled: Bool = true,
        weEnabled: Bool = false,
        weType: String? = nil,
        weDiff: Int = 0,
        weLevel: String = ""
    ) -> ChunithmMusicData {
        let charts = ChunithmMusicData.Charts(
            basic: .init(enabled: !levels[0].isEmpty, constant: constants[0], level: levels[0], charter: nil),
            advanced: .init(enabled: !levels[1].isEmpty, constant: constants[1], level: levels[1], charter: nil),
            expert: .init(enabled: !levels[2].isEmpty, constant: constants[2], level: levels[2], charter: nil),
            master: .init(enabled: !levels[3].isEmpty, constant: constants[3], level: levels[3], charter: nil),
            ultima: .init(enabled: ultimaEnabled && !levels[4].isEmpty, constant: constants[4], level: levels[4], charter: nil),
            worldsend: .init(enabled: weEnabled, constant: 0.0, level: weLevel, charter: nil, wetype: weType, wediff: weDiff)
        )
        return ChunithmMusicData(
            musicID: musicId,
            title: title,
            artist: "Chu Artist",
            genre: genre,
            bpm: 190,
            from: from,
            charts: charts
        )
    }

    // MARK: - 1. Best Summary & Pre-indexing

    func testBestSummaryFormattingAndPreindexMaps() {
        let maiSummary = SongListBestSummary.maimai(achievements: 100.29, grade: "sssp")
        XCTAssertEqual(maiSummary.numericScore, 100.29, accuracy: 0.0001)
        XCTAssertEqual(maiSummary.formattedScore, "100.2900%")
        XCTAssertEqual(maiSummary.grade, "SSSP".replacingOccurrences(of: "P", with: "+")) // "SSS+"

        let chuSummary = SongListBestSummary.chunithm(score: 1_009_042, grade: "SSS+")
        XCTAssertEqual(chuSummary.numericScore, 1_009_042)
        XCTAssertEqual(chuSummary.formattedScore, "1,009,042")
        XCTAssertEqual(chuSummary.grade, "SSS+")

        // Maimai best map keeps highest score per (musicId, levelIndex)
        let maiBests = [
            UserMaimaiBestScoreEntry(
                musicId: 200, levelIndex: 3, type: "DX", achievements: 99.5,
                dxScore: 2000, judgeStatus: "", syncStatus: "", lastModified: 1, associatedSong: nil
            ),
            UserMaimaiBestScoreEntry(
                musicId: 200, levelIndex: 3, type: "DX", achievements: 100.5123,
                dxScore: 2100, judgeStatus: "fc", syncStatus: "", lastModified: 2, associatedSong: nil
            ),
            UserMaimaiBestScoreEntry(
                musicId: 200, levelIndex: 2, type: "DX", achievements: 100.1,
                dxScore: 1800, judgeStatus: "", syncStatus: "", lastModified: 3, associatedSong: nil
            )
        ]
        let maiMap = SongListLogic.buildMaimaiBestMap(best: maiBests)
        XCTAssertEqual(maiMap[200]?[3]?.formattedScore, "100.5123%")
        XCTAssertEqual(maiMap[200]?[3]?.grade, "SSS+")
        XCTAssertEqual(maiMap[200]?[2]?.grade, "SSS")

        // Chunithm best map keeps highest score per (musicId, levelIndex)
        let chuBests = [
            UserChunithmBestScoreEntry(
                musicId: 300, levelIndex: 3, score: 1_005_000, rankIndex: 11,
                clearStatus: "clear", judgeStatus: "", chainStatus: "", lastModified: 1, associatedSong: nil
            ),
            UserChunithmBestScoreEntry(
                musicId: 300, levelIndex: 3, score: 1_008_500, rankIndex: 12,
                clearStatus: "clear", judgeStatus: "fullcombo", chainStatus: "", lastModified: 2, associatedSong: nil
            )
        ]
        let chuMap = SongListLogic.buildChunithmBestMap(best: chuBests)
        XCTAssertEqual(chuMap[300]?[3]?.formattedScore, "1,008,500")
        XCTAssertEqual(chuMap[300]?[3]?.grade, "SSS")

        // Fav set handles trailing commas, whitespace, and blanks cleanly
        XCTAssertEqual(SongListLogic.buildFavSet(favList: " 1, 20 ,, 305, "), Set(["1", "20", "305"]))
        XCTAssertEqual(SongListLogic.buildFavSet(favList: ""), Set<String>())
    }

    func testDefaultSortDoesNotCountAsActiveFilter() {
        var o = SongListFilterOptions()
        XCTAssertEqual(SongListLogic.activeFilterCount(option: o, isMaimai: true), 0)
        XCTAssertFalse(SongListLogic.isFilterOrSearchActive(option: o, searchText: "", isMaimai: true))
        o.sortBy = .level
        XCTAssertEqual(SongListLogic.activeFilterCount(option: o, isMaimai: true), 1)
        o = SongListFilterOptions()
        o.sortOrientation = .ascent
        XCTAssertEqual(SongListLogic.activeFilterCount(option: o, isMaimai: false), 1)
        o = SongListFilterOptions()
        o.sortEnabled = false
        XCTAssertEqual(SongListLogic.activeFilterCount(option: o, isMaimai: false), 0)
    }

    func testDefaultSortIsReleaseDescending() {
        let o = SongListFilterOptions()
        XCTAssertTrue(o.sortEnabled)
        XCTAssertEqual(o.sortBy, .release)
        XCTAssertEqual(o.sortOrientation, .descent)
    }

    // MARK: - 2. Active Filter Count & Active State

    func testActiveFilterCountAndFilterOrSearchActive() {
        let defaultOpt = SongListFilterOptions()
        XCTAssertEqual(SongListLogic.activeFilterCount(option: defaultOpt, isMaimai: true), 0)
        XCTAssertEqual(SongListLogic.activeFilterCount(option: defaultOpt, isMaimai: false), 0)
        XCTAssertFalse(SongListLogic.isFilterOrSearchActive(option: defaultOpt, searchText: "", isMaimai: true))
        XCTAssertFalse(SongListLogic.isFilterOrSearchActive(option: defaultOpt, searchText: "   \n ", isMaimai: false))
        XCTAssertTrue(SongListLogic.isFilterOrSearchActive(option: defaultOpt, searchText: "Alpha", isMaimai: true))

        var maiOpt = SongListFilterOptions()
        maiOpt.onlyShowLoved = true
        maiOpt.hideNotPlayed = true
        maiOpt.sortEnabled = true
        maiOpt.sortBy = .level // non-default sort counts as one active filter
        maiOpt.levelSelection = ["14"]
        maiOpt.genreSelection = ["POPS"]
        maiOpt.versionSelection = ["DX"]
        maiOpt.hideUtage = false
        maiOpt.hideWorldsEnd = false // ignored for maimai count
        XCTAssertEqual(SongListLogic.activeFilterCount(option: maiOpt, isMaimai: true), 7)

        var chuOpt = SongListFilterOptions()
        chuOpt.hideUtage = false // ignored for chunithm count
        XCTAssertEqual(SongListLogic.activeFilterCount(option: chuOpt, isMaimai: false), 0)
        chuOpt.hideWorldsEnd = false
        XCTAssertEqual(SongListLogic.activeFilterCount(option: chuOpt, isMaimai: false), 1)
    }

    // MARK: - 3. Sort Presets & Sort Chip Labels

    func testSortPresetsKeepTargetDifficultyAndLabels() {
        var opt = SongListFilterOptions()
        opt.sortEnabled = false // unsorted baseline; the default is now release-descending
        XCTAssertEqual(opt.sortDifficulty, 3, "default target difficulty is Master")
        XCTAssertEqual(SongListLogic.sortChipLabel(option: opt, isMaimai: true), "排序")
        XCTAssertNil(SongListLogic.currentPreset(of: opt))

        // Presets enable sorting, descending, and never touch the target difficulty.
        opt.sortDifficulty = 4
        SongListLogic.apply(preset: .constant, to: &opt)
        XCTAssertTrue(opt.sortEnabled)
        XCTAssertEqual(opt.sortBy, .constant)
        XCTAssertEqual(opt.sortOrientation, .descent)
        XCTAssertEqual(opt.sortDifficulty, 4)
        XCTAssertEqual(SongListLogic.currentPreset(of: opt), .constant)
        XCTAssertEqual(SongListLogic.sortChipLabel(option: opt, isMaimai: true), "Re:M 定数↓")
        XCTAssertEqual(SongListLogic.sortChipLabel(option: opt, isMaimai: false), "ULT 定数↓")

        SongListLogic.apply(preset: .score, to: &opt)
        XCTAssertEqual(opt.sortBy, .score)
        SongListLogic.apply(preset: .level, to: &opt)
        XCTAssertEqual(opt.sortBy, .level)
        SongListLogic.apply(preset: .bpm, to: &opt)
        XCTAssertEqual(opt.sortBy, .bpm)
        XCTAssertEqual(SongListLogic.sortChipLabel(option: opt, isMaimai: true), "BPM ↓")

        SongListLogic.apply(preset: .release, to: &opt)
        XCTAssertTrue(opt.sortEnabled)
        XCTAssertEqual(opt.sortBy, .release)
        XCTAssertEqual(opt.sortOrientation, .descent)
        XCTAssertEqual(opt.sortDifficulty, 4)
        XCTAssertEqual(SongListLogic.currentPreset(of: opt), .release)
        XCTAssertEqual(SongListLogic.sortChipLabel(option: opt, isMaimai: true), "发布时间 ↓")
        XCTAssertEqual(SongListLogic.sortChipLabel(option: opt, isMaimai: false), "发布时间 ↓")

        opt.sortOrientation = .ascent
        XCTAssertEqual(SongListLogic.sortChipLabel(option: opt, isMaimai: true), "发布时间 ↑")
        XCTAssertNil(SongListLogic.currentPreset(of: opt), "ascending release is not a menu preset")

        // Random orientation configured via filter sheet keeps "乱序" label, nil preset, and reshuffle support.
        opt.sortOrientation = .random
        XCTAssertTrue(SongListLogic.isShuffleActive(opt))
        XCTAssertNil(SongListLogic.currentPreset(of: opt))
        XCTAssertEqual(SongListLogic.sortChipLabel(option: opt, isMaimai: true), "乱序")

        SongListLogic.disableSort(&opt)
        XCTAssertFalse(opt.sortEnabled)
        XCTAssertFalse(SongListLogic.isShuffleActive(opt))
        XCTAssertEqual(SongListLogic.sortChipLabel(option: opt, isMaimai: true), "排序")

        // Other sort configurations
        opt.sortEnabled = true
        opt.sortDifficulty = 4
        opt.sortBy = .level
        opt.sortOrientation = .ascent
        XCTAssertEqual(SongListLogic.sortChipLabel(option: opt, isMaimai: true), "Re:M 等级↑")
        XCTAssertEqual(SongListLogic.sortChipLabel(option: opt, isMaimai: false), "ULT 等级↑")
        XCTAssertNil(SongListLogic.currentPreset(of: opt), "ascending is not a menu preset")

        opt.sortBy = .score
        opt.sortOrientation = .descent
        XCTAssertEqual(SongListLogic.sortChipLabel(option: opt, isMaimai: false), "ULT 成绩↓")
    }

    func testAvailableSortPresetsSmartHiding() {
        XCTAssertFalse(SongListSortPreset.allCases.contains { $0.title == "乱序" })
        XCTAssertEqual(
            SongListSortPreset.allCases.map(\.title),
            ["定数（高→低）", "等级（高→低）", "成绩（高→低）", "BPM（高→低）", "发布时间（新→旧）"]
        )

        var opt = SongListFilterOptions()
        XCTAssertEqual(
            SongListLogic.availableSortPresets(for: opt, hasScores: true),
            [.constant, .level, .score, .bpm, .release]
        )

        // Single level hides .level
        opt.levelSelection = ["14"]
        XCTAssertEqual(
            SongListLogic.availableSortPresets(for: opt, hasScores: true),
            [.constant, .score, .bpm, .release]
        )

        // Multiple levels keep .level
        opt.levelSelection = ["13+", "14"]
        XCTAssertEqual(
            SongListLogic.availableSortPresets(for: opt, hasScores: true),
            [.constant, .level, .score, .bpm, .release]
        )

        // No scores hides .score
        opt.levelSelection = []
        XCTAssertEqual(
            SongListLogic.availableSortPresets(for: opt, hasScores: false),
            [.constant, .level, .bpm, .release]
        )

        // Both single level and no scores
        opt.levelSelection = ["13+"]
        XCTAssertEqual(
            SongListLogic.availableSortPresets(for: opt, hasScores: false),
            [.constant, .bpm, .release]
        )

        // Single version still keeps .release
        opt.levelSelection = []
        opt.versionSelection = ["maimai DX"]
        XCTAssertEqual(
            SongListLogic.availableSortPresets(for: opt, hasScores: true),
            [.constant, .level, .score, .bpm, .release]
        )
    }

    // MARK: - 4. Row Metrics, Grade Badges & Highlighted Difficulty

    func testRowMetricGradeBadgeAndHighlightedDifficulty() {
        let best = SongListBestSummary.maimai(achievements: 100.29, grade: "SSS")

        // Sort disabled -> no highlight, no metric, no grade badge
        var opt = SongListFilterOptions()
        XCTAssertNil(SongListLogic.highlightedDifficultyIndex(option: opt))
        XCTAssertNil(SongListLogic.rowMetric(option: opt, bestSummary: best, constant: 14.1, bpm: 178))
        XCTAssertNil(SongListLogic.rowGradeBadgeText(option: opt, bestSummary: best))

        // Sort by level -> highlights difficulty, metric & grade stay nil
        opt.sortEnabled = true
        opt.sortBy = .level
        opt.sortDifficulty = 3
        XCTAssertEqual(SongListLogic.highlightedDifficultyIndex(option: opt), 3)
        XCTAssertNil(SongListLogic.rowMetric(option: opt, bestSummary: best, constant: 14.1, bpm: 178))
        XCTAssertNil(SongListLogic.rowGradeBadgeText(option: opt, bestSummary: best))

        // Sort by constant -> shows constant when > 0, nil when <= 0
        opt.sortBy = .constant
        XCTAssertEqual(SongListLogic.highlightedDifficultyIndex(option: opt), 3)
        XCTAssertEqual(
            SongListLogic.rowMetric(option: opt, bestSummary: best, constant: 14.1, bpm: 178),
            SongListRowMetric(text: "14.1", isMuted: false)
        )
        XCTAssertNil(SongListLogic.rowMetric(option: opt, bestSummary: best, constant: 0.0, bpm: 178))
        XCTAssertNil(SongListLogic.rowGradeBadgeText(option: opt, bestSummary: best))

        // Sort by BPM -> no highlighted difficulty, shows BPM text, no grade badge
        opt.sortBy = .bpm
        XCTAssertNil(SongListLogic.highlightedDifficultyIndex(option: opt))
        XCTAssertEqual(
            SongListLogic.rowMetric(option: opt, bestSummary: best, constant: 14.1, bpm: 178),
            SongListRowMetric(text: "BPM 178", isMuted: false)
        )
        XCTAssertNil(SongListLogic.rowGradeBadgeText(option: opt, bestSummary: best))

        // Sort by release -> no highlighted difficulty, shows version title when non-empty, nil otherwise
        opt.sortBy = .release
        opt.sortOrientation = .descent
        XCTAssertNil(
            SongListLogic.rowMetric(option: opt, bestSummary: best, constant: 14.1, bpm: 178, releaseVersionTitle: "maimai DX"),
            "release + descending hides the version name"
        )
        opt.sortOrientation = .ascent
        XCTAssertNil(SongListLogic.highlightedDifficultyIndex(option: opt))
        XCTAssertEqual(
            SongListLogic.rowMetric(
                option: opt,
                bestSummary: best,
                constant: 14.1,
                bpm: 178,
                releaseVersionTitle: "maimai DX"
            ),
            SongListRowMetric(text: "maimai DX", isMuted: false)
        )
        XCTAssertNil(
            SongListLogic.rowMetric(
                option: opt,
                bestSummary: best,
                constant: 14.1,
                bpm: 178,
                releaseVersionTitle: nil
            )
        )
        XCTAssertNil(
            SongListLogic.rowMetric(
                option: opt,
                bestSummary: best,
                constant: 14.1,
                bpm: 178,
                releaseVersionTitle: ""
            )
        )
        XCTAssertNil(SongListLogic.rowGradeBadgeText(option: opt, bestSummary: best))

        // Sort by score -> shows score + grade badge when played; muted "未游玩" + nil grade when unplayed
        opt.sortBy = .score
        XCTAssertEqual(SongListLogic.highlightedDifficultyIndex(option: opt), 3)
        XCTAssertEqual(
            SongListLogic.rowMetric(option: opt, bestSummary: best, constant: 14.1, bpm: 178),
            SongListRowMetric(text: "100.2900%", isMuted: false)
        )
        XCTAssertEqual(SongListLogic.rowGradeBadgeText(option: opt, bestSummary: best), "SSS")

        XCTAssertEqual(
            SongListLogic.rowMetric(option: opt, bestSummary: nil, constant: 14.1, bpm: 178),
            SongListRowMetric(text: "未游玩", isMuted: true)
        )
        XCTAssertNil(SongListLogic.rowGradeBadgeText(option: opt, bestSummary: nil))
    }

    // MARK: - 5. Special Chart Labels, Difficulty Badges & Duplicate DX/SD Tag

    func testSpecialChartLabelsDifficultyBadgesAndChartTypeTag() {
        let weSong = makeChuSong(musicId: 8001, weEnabled: true, weType: "狂", weDiff: 4)
        XCTAssertEqual(SongListLogic.chunithmSpecialBadgeText(for: weSong), "WORLD'S END · 狂 ★4")

        let weNoType = makeChuSong(musicId: 8002, weEnabled: true, weType: nil, weDiff: 3)
        XCTAssertEqual(SongListLogic.chunithmSpecialBadgeText(for: weNoType), "WORLD'S END · ★3")

        let weFallback = makeChuSong(musicId: 8003, weEnabled: true, weType: "", weDiff: 0, weLevel: "招")
        XCTAssertEqual(SongListLogic.chunithmSpecialBadgeText(for: weFallback), "WORLD'S END · 招")

        let normalChu = makeChuSong(musicId: 10, ultimaEnabled: false)
        XCTAssertNil(SongListLogic.chunithmSpecialBadgeText(for: normalChu))
        XCTAssertEqual(
            SongListLogic.chunithmDifficultyBadges(for: normalChu),
            [
                SongListDifficultyBadge(levelIndex: 0, levelText: "3", constantText: "3.0"),
                SongListDifficultyBadge(levelIndex: 1, levelText: "7+", constantText: "7.7"),
                SongListDifficultyBadge(levelIndex: 2, levelText: "11", constantText: "11.2"),
                SongListDifficultyBadge(levelIndex: 3, levelText: "13+", constantText: "13.9")
            ]
        )

        let utageSong = makeMaiSong(musicId: 300, genre: "宴会場", level: ["14?", "", "", "", ""])
        XCTAssertEqual(SongListLogic.maimaiSpecialBadgeText(for: utageSong), "宴会场 · 14?")

        let emptyUtage = makeMaiSong(musicId: 301, genre: "宴会場", level: ["", "0", "", "", ""])
        XCTAssertEqual(SongListLogic.maimaiSpecialBadgeText(for: emptyUtage), "宴会场")

        let normalMai = makeMaiSong(musicId: 101, level: ["4", "7+", "11+", "13+", "0"])
        XCTAssertNil(SongListLogic.maimaiSpecialBadgeText(for: normalMai))
        XCTAssertEqual(
            SongListLogic.maimaiDifficultyBadges(for: normalMai),
            [
                SongListDifficultyBadge(levelIndex: 0, levelText: "4", constantText: "4.0"),
                SongListDifficultyBadge(levelIndex: 1, levelText: "7+", constantText: "7.5"),
                SongListDifficultyBadge(levelIndex: 2, levelText: "11+", constantText: "11.8"),
                SongListDifficultyBadge(levelIndex: 3, levelText: "13+", constantText: "13.8")
            ]
        )

        // Missing constant (0) -> nil, and display falls back to the level text
        let noConst = makeMaiSong(musicId: 102, level: ["4", "7+", "11+", "13+", "14"], constants: [4.0, 7.5, 11.8, 0, 14.5])
        let noConstBadges = SongListLogic.maimaiDifficultyBadges(for: noConst)
        XCTAssertEqual(noConstBadges[3].constantText, nil)
        XCTAssertEqual(noConstBadges[3].displayText(showsConstant: true), "13+")
        XCTAssertEqual(noConstBadges[3].displayText(showsConstant: false), "13+")
        XCTAssertEqual(noConstBadges[2].displayText(showsConstant: true), "11.8")
        XCTAssertEqual(noConstBadges[2].displayText(showsConstant: false), "11+")
        let shortConst = makeMaiSong(musicId: 103, level: ["4", "7+", "11+", "13+", "14"], constants: [4.0])
        XCTAssertNil(SongListLogic.maimaiDifficultyBadges(for: shortConst)[2].constantText)

        let noConstChu = makeChuSong(musicId: 11, constants: [3.0, 7.7, 11.2, 0.0, 14.8])
        let chuBadges = SongListLogic.chunithmDifficultyBadges(for: noConstChu)
        XCTAssertEqual(chuBadges.first(where: { $0.levelIndex == 3 })?.constantText, nil)
        XCTAssertEqual(chuBadges.first(where: { $0.levelIndex == 3 })?.displayText(showsConstant: true), "13+")
        XCTAssertEqual(chuBadges.first(where: { $0.levelIndex == 4 })?.displayText(showsConstant: true), "14.8")

        // Duplicate title tags
        let dupTitles: Set<String> = ["Shared Song"]
        let dupDX = makeMaiSong(musicId: 10101, title: "Shared Song", type: "DX")
        let dupSD = makeMaiSong(musicId: 101, title: "Shared Song", type: "SD")
        let uniqueDX = makeMaiSong(musicId: 10202, title: "Unique DX", type: "DX")

        XCTAssertEqual(SongListLogic.maimaiChartTypeTag(for: dupDX, duplicateTitles: dupTitles), SongListChartTypeTag(text: "DX", isDX: true))
        XCTAssertEqual(SongListLogic.maimaiChartTypeTag(for: dupSD, duplicateTitles: dupTitles), SongListChartTypeTag(text: "标准", isDX: false))
        XCTAssertNil(SongListLogic.maimaiChartTypeTag(for: uniqueDX, duplicateTitles: dupTitles))
    }

    // MARK: - 6. Facet Chips & Individual Removal

    func testActiveFacetChipsAndClearFacet() {
        var opt = SongListFilterOptions()
        XCTAssertEqual(SongListLogic.activeFacetChips(from: opt), [])

        opt.levelSelection = ["14", "14+"]
        opt.genreSelection = ["流行&动漫"]
        opt.versionSelection = ["maimai DX", "Splash", "UNiVERSE"]
        XCTAssertEqual(
            SongListLogic.activeFacetChips(from: opt),
            [
                SongListActiveFacetChip(facet: .level, label: "等级 14·14+"),
                SongListActiveFacetChip(facet: .genre, label: "流行&动漫"),
                SongListActiveFacetChip(facet: .version, label: "版本 · 3")
            ]
        )

        opt.levelSelection = ["13+", "14", "14+"]
        XCTAssertEqual(SongListLogic.activeFacetChips(from: opt).first?.label, "等级 13+ 等3项")

        SongListLogic.clearFacet(.level, in: &opt)
        XCTAssertTrue(opt.levelSelection.isEmpty)
        XCTAssertEqual(opt.genreSelection, ["流行&动漫"])
        XCTAssertEqual(opt.versionSelection.count, 3)

        SongListLogic.clearFacet(.genre, in: &opt)
        XCTAssertTrue(opt.genreSelection.isEmpty)

        SongListLogic.clearFacet(.version, in: &opt)
        XCTAssertTrue(opt.versionSelection.isEmpty)
    }

    // MARK: - 7. Fallback Options for New / Empty-Record Users

    func testFallbackOptionsWhenPreferredListsAreEmpty() {
        let songs = [
            makeMaiSong(musicId: 1, level: ["10+", "12", "13+", "14"]),
            makeMaiSong(musicId: 2, genre: "宴会場", level: ["15?", "", "", "", ""])
        ]
        XCTAssertEqual(SongListLogic.maimaiLevelOptions(preferred: ["7", "8"], songs: songs), ["7", "8"])
        XCTAssertEqual(SongListLogic.maimaiLevelOptions(preferred: [], songs: songs), ["10+", "12", "13+", "14"])

        let musics = [
            makeChuSong(musicId: 1, genre: "G1", from: "V1", levels: ["1", "5", "10+", "13", "14+"]),
            makeChuSong(musicId: 2, genre: "G2", from: "V2", levels: ["2", "6", "11", "14", ""], ultimaEnabled: false)
        ]
        XCTAssertEqual(SongListLogic.chunithmLevelOptions(preferred: [], musics: musics), ["1", "2", "5", "6", "10+", "11", "13", "14", "14+"])
        XCTAssertEqual(SongListLogic.chunithmGenreOptions(preferred: [], musics: musics), ["G1", "G2"])
        XCTAssertEqual(SongListLogic.chunithmVersionOptions(preferred: [], musics: musics), ["V1", "V2"])
    }

    // MARK: - Batch 3: source change detection

    private func maiBest(_ achievements: Double, musicId: Int = 200, level: Int = 3) -> UserMaimaiBestScoreEntry {
        UserMaimaiBestScoreEntry(
            musicId: musicId, levelIndex: level, type: "DX", achievements: achievements,
            dxScore: 2000, judgeStatus: "", syncStatus: "", lastModified: 1, associatedSong: nil
        )
    }

    private func snapshot(
        maiSongs: [MaimaiSongData] = [],
        maiBest: [UserMaimaiBestScoreEntry] = [],
        chuMusics: [ChunithmMusicData] = [],
        maiFav: String = "",
        chuFav: String = ""
    ) -> SongListSourceSnapshot {
        SongListSourceSnapshot(
            chuMusics: chuMusics, chuBest: [],
            maiSongs: maiSongs, maiBest: maiBest,
            versionList: [], genreList: [],
            chuFavList: chuFav, maiFavList: maiFav
        )
    }

    func testSourceChangeDiffDetectsSameCountMutations() {
        let songs = [makeMaiSong(musicId: 1, title: "A"), makeMaiSong(musicId: 2, title: "B")]
        let chus = [makeChuSong(musicId: 10, title: "C")]
        let best = [maiBest(99.0), maiBest(98.0, level: 2)]
        let old = snapshot(maiSongs: songs, maiBest: best, chuMusics: chus)

        // identical content, distinct buffers
        XCTAssertTrue(SongListSourceChange.diff(
            old: old, new: snapshot(maiSongs: songs.map { $0 }, maiBest: best.map { $0 }, chuMusics: chus.map { $0 })
        ).isEmpty)

        // same count, one score changed
        var newBest = best
        newBest[1] = maiBest(100.2, level: 2)
        XCTAssertEqual(
            SongListSourceChange.diff(old: old, new: snapshot(maiSongs: songs, maiBest: newBest, chuMusics: chus)),
            [.scores]
        )

        // same count, title changed
        var renamed = songs
        renamed[0] = makeMaiSong(musicId: 1, title: "A2")
        XCTAssertEqual(
            SongListSourceChange.diff(old: old, new: snapshot(maiSongs: renamed, maiBest: best, chuMusics: chus)),
            [.library]
        )

        // same count, constants changed
        var recon = songs
        recon[1] = makeMaiSong(musicId: 2, title: "B", constants: [4.0, 7.5, 11.8, 13.9, 14.5])
        XCTAssertEqual(
            SongListSourceChange.diff(old: old, new: snapshot(maiSongs: recon, maiBest: best, chuMusics: chus)),
            [.library]
        )

        // chunithm library: same count, constant changed
        let chusChanged = [makeChuSong(musicId: 10, title: "C", constants: [3.0, 7.7, 11.2, 13.8, 14.8])]
        XCTAssertEqual(
            SongListSourceChange.diff(old: old, new: snapshot(maiSongs: songs, maiBest: best, chuMusics: chusChanged)),
            [.library]
        )

        // favorites only
        XCTAssertEqual(
            SongListSourceChange.diff(old: old, new: snapshot(maiSongs: songs, maiBest: best, chuMusics: chus, maiFav: "1,2")),
            [.favorites]
        )

        // first time: everything
        XCTAssertEqual(SongListSourceChange.diff(old: nil, new: old), [.library, .scores, .favorites])
    }

    func testSourceChangeRebuildDecision() {
        XCTAssertFalse(SongListSourceChange.needsListRebuild([], onlyShowLoved: true))
        XCTAssertTrue(SongListSourceChange.needsListRebuild([.library], onlyShowLoved: false))
        XCTAssertTrue(SongListSourceChange.needsListRebuild([.scores], onlyShowLoved: false))
        XCTAssertFalse(SongListSourceChange.needsListRebuild([.favorites], onlyShowLoved: false))
        XCTAssertTrue(SongListSourceChange.needsListRebuild([.favorites], onlyShowLoved: true))
    }

    // MARK: - Batch 5: missing chart vs unplayed, shuffle, hidden special charts, search, count memo

    func testRowMetricDistinguishesMissingChartFromUnplayed() {
        var opt = SongListFilterOptions()
        opt.sortEnabled = true
        opt.sortDifficulty = 4
        opt.sortBy = .score

        // Chart exists, no score -> muted "未游玩"
        XCTAssertEqual(
            SongListLogic.rowMetric(option: opt, bestSummary: nil, constant: 14.5, bpm: 180, chartExists: true),
            SongListRowMetric(text: "未游玩", isMuted: true)
        )
        // Chart missing -> muted "无此难度" instead, for score / constant / level
        for key in [CFQSortKey.score, .constant, .level] {
            opt.sortBy = key
            XCTAssertEqual(
                SongListLogic.rowMetric(option: opt, bestSummary: nil, constant: 0, bpm: 180, chartExists: false),
                SongListRowMetric(text: "无此难度", isMuted: true),
                "\(key)"
            )
        }
        // BPM and release do not depend on the target chart
        opt.sortBy = .bpm
        XCTAssertEqual(
            SongListLogic.rowMetric(option: opt, bestSummary: nil, constant: 0, bpm: 180, chartExists: false),
            SongListRowMetric(text: "BPM 180", isMuted: false)
        )
        opt.sortBy = .release
        opt.sortOrientation = .ascent
        XCTAssertEqual(
            SongListLogic.rowMetric(
                option: opt,
                bestSummary: nil,
                constant: 0,
                bpm: 180,
                chartExists: false,
                releaseVersionTitle: "CHUNITHM NEW"
            ),
            SongListRowMetric(text: "CHUNITHM NEW", isMuted: false)
        )
    }

    func testChartExistenceHelpers() {
        let full = makeMaiSong(musicId: 1)
        let noReMaster = makeMaiSong(musicId: 2, level: ["4", "7+", "11+", "13+"], constants: [4.0, 7.5, 11.8, 13.8])
        let blankReMaster = makeMaiSong(musicId: 3, level: ["4", "7+", "11+", "13+", " "], constants: [4.0, 7.5, 11.8, 13.8, 0])
        XCTAssertTrue(SongListFilter.maimaiChartExists(full, levelIndex: 4))
        XCTAssertFalse(SongListFilter.maimaiChartExists(noReMaster, levelIndex: 4))
        XCTAssertFalse(SongListFilter.maimaiChartExists(blankReMaster, levelIndex: 4))
        XCTAssertTrue(SongListFilter.maimaiChartExists(noReMaster, levelIndex: 3))

        let withUltima = makeChuSong(musicId: 1)
        let noUltima = makeChuSong(musicId: 2, ultimaEnabled: false)
        XCTAssertTrue(SongListFilter.chunithmChartExists(withUltima, levelIndex: 4))
        XCTAssertFalse(SongListFilter.chunithmChartExists(noUltima, levelIndex: 4))
        XCTAssertTrue(SongListFilter.chunithmChartExists(noUltima, levelIndex: 3))
    }

    func testShuffleDisablesHighlightMetricGradeAndDetailLevel() {
        let best = SongListBestSummary.maimai(achievements: 100.29, grade: "SSS")
        var opt = SongListFilterOptions()
        opt.sortEnabled = true
        opt.sortBy = .score
        opt.sortDifficulty = 3
        opt.sortOrientation = .descent
        XCTAssertEqual(SongListLogic.highlightedDifficultyIndex(option: opt), 3)
        XCTAssertEqual(SongListLogic.detailInitialLevelIndex(option: opt, chartExists: true), 3)
        XCTAssertNil(SongListLogic.detailInitialLevelIndex(option: opt, chartExists: false))

        opt.sortOrientation = .random
        XCTAssertNil(SongListLogic.highlightedDifficultyIndex(option: opt))
        XCTAssertNil(SongListLogic.detailInitialLevelIndex(option: opt, chartExists: true))
        XCTAssertNil(SongListLogic.rowMetric(option: opt, bestSummary: best, constant: 14.1, bpm: 178))
        XCTAssertNil(SongListLogic.rowGradeBadgeText(option: opt, bestSummary: best))
    }

    func testHiddenSpecialChartLogic() {
        var opt = SongListFilterOptions()
        // Hide switch on (default): 3 extra results would appear when shown.
        XCTAssertEqual(SongListLogic.hiddenSpecialCount(option: opt, isMaimai: true, resultCount: 0, countWithSpecialShown: 3), 3)
        XCTAssertEqual(SongListLogic.hiddenSpecialCount(option: opt, isMaimai: false, resultCount: 2, countWithSpecialShown: 5), 3)
        XCTAssertEqual(SongListLogic.hiddenSpecialCount(option: opt, isMaimai: true, resultCount: 4, countWithSpecialShown: 4), 0)
        // Hide switch off: nothing is hidden.
        opt.hideUtage = false
        XCTAssertEqual(SongListLogic.hiddenSpecialCount(option: opt, isMaimai: true, resultCount: 0, countWithSpecialShown: 3), 0)
        // The chunithm switch is independent of the maimai one.
        XCTAssertEqual(SongListLogic.hiddenSpecialCount(option: opt, isMaimai: false, resultCount: 0, countWithSpecialShown: 3), 3)

        var facets = SongListFilterOptions()
        XCTAssertFalse(SongListLogic.selectionTargetsSpecialCharts(option: facets, isMaimai: true))
        facets.genreSelection = ["宴会場"]
        XCTAssertTrue(SongListLogic.selectionTargetsSpecialCharts(option: facets, isMaimai: true))
        facets.genreSelection = ["宴会场"]
        XCTAssertTrue(SongListLogic.selectionTargetsSpecialCharts(option: facets, isMaimai: true, utageGenreTitle: nil))
        facets.genreSelection = ["Utage Title"]
        XCTAssertFalse(SongListLogic.selectionTargetsSpecialCharts(option: facets, isMaimai: true))
        XCTAssertTrue(SongListLogic.selectionTargetsSpecialCharts(option: facets, isMaimai: true, utageGenreTitle: "Utage Title"))
        facets.genreSelection = []
        facets.levelSelection = ["14?"]
        XCTAssertTrue(SongListLogic.selectionTargetsSpecialCharts(option: facets, isMaimai: true))
        facets.levelSelection = ["14"]
        XCTAssertFalse(SongListLogic.selectionTargetsSpecialCharts(option: facets, isMaimai: true))
        facets.levelSelection = ["狂 ⭐️3"]
        XCTAssertTrue(SongListLogic.selectionTargetsSpecialCharts(option: facets, isMaimai: false))

        XCTAssertEqual(SongListLogic.showSpecialChartsActionTitle(isMaimai: true), "显示宴会场谱面")
        XCTAssertEqual(SongListLogic.showSpecialChartsActionTitle(isMaimai: false), "显示 World's End 谱面")
        XCTAssertEqual(SongListLogic.hiddenSpecialHeaderText(count: 5, isMaimai: true), "已隐藏 5 首宴会场谱面")
    }

    func testSearchDebounceHelpers() {
        XCTAssertEqual(SongListLogic.searchDebounceDelay(for: ""), 0)
        XCTAssertEqual(SongListLogic.searchDebounceDelay(for: "   "), 0)
        XCTAssertGreaterThan(SongListLogic.searchDebounceDelay(for: "a"), 0)
        XCTAssertLessThanOrEqual(SongListLogic.searchDebounceDelay(for: "a"), 250_000_000)
        XCTAssertGreaterThanOrEqual(SongListLogic.searchDebounceDelay(for: "a"), 200_000_000)

        // Trimmed-equal text must not trigger another full refresh (onSubmit after debounce).
        XCTAssertFalse(SongListLogic.searchNeedsRefresh(applied: "alpha", new: "alpha"))
        XCTAssertFalse(SongListLogic.searchNeedsRefresh(applied: "alpha", new: " alpha "))
        XCTAssertTrue(SongListLogic.searchNeedsRefresh(applied: "alpha", new: "alph"))
        XCTAssertTrue(SongListLogic.searchNeedsRefresh(applied: "alpha", new: ""))
    }

    func testMatchCountMemoIgnoresSortOnlyChanges() {
        var memo = SongListMatchCountMemo()
        var computeCalls = 0
        let compute: (SongListFilterOptions) -> Int = { _ in
            computeCalls += 1
            return 42
        }

        var opt = SongListFilterOptions()
        XCTAssertEqual(memo.count(for: opt, compute: compute), 42)
        XCTAssertEqual(computeCalls, 1)

        // sort-only changes hit the memo
        opt.sortEnabled = true
        opt.sortBy = .bpm
        opt.sortOrientation = .random
        opt.sortDifficulty = 1
        XCTAssertEqual(memo.count(for: opt, compute: compute), 42)
        XCTAssertEqual(computeCalls, 1)

        // a filter-relevant change recomputes
        opt.hideNotPlayed = true
        _ = memo.count(for: opt, compute: compute)
        XCTAssertEqual(computeCalls, 2)

        memo.invalidate()
        _ = memo.count(for: opt, compute: compute)
        XCTAssertEqual(computeCalls, 3)

        var a = SongListFilterOptions(); a.sortBy = .bpm; a.sortEnabled = true
        XCTAssertEqual(SongListFilter.normalizedForCounting(a), SongListFilter.normalizedForCounting(SongListFilterOptions()))
    }
}
