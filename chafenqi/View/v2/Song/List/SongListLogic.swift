//
//  SongListLogic.swift
//  chafenqi
//
//  Pure logic and presentation models for the redesigned song list & filter sheet.
//

import Foundation

struct SongListBestSummary: Equatable, Hashable, Sendable {
    let numericScore: Double
    let formattedScore: String
    let grade: String

    static func maimai(achievements: Double, grade: String) -> SongListBestSummary {
        SongListBestSummary(
            numericScore: achievements,
            formattedScore: SongDetailLogic.formatMaimaiScore(achievements),
            grade: grade.displayRate
        )
    }

    static func chunithm(score: Int, grade: String) -> SongListBestSummary {
        SongListBestSummary(
            numericScore: Double(score),
            formattedScore: SongDetailLogic.formatChunithmScore(score),
            grade: grade.displayRate
        )
    }
}

struct SongListRowMetric: Equatable, Sendable {
    let text: String
    let isMuted: Bool
}

struct SongListDifficultyBadge: Identifiable, Equatable, Sendable {
    var id: Int { levelIndex }
    let levelIndex: Int
    let levelText: String
    /// Chart constant formatted as "14.8"; nil when the constant is missing (0 or absent).
    let constantText: String?

    init(levelIndex: Int, levelText: String, constantText: String? = nil) {
        self.levelIndex = levelIndex
        self.levelText = levelText
        self.constantText = constantText
    }

    /// Text shown in the row chip: the constant when requested and known, otherwise the level.
    func displayText(showsConstant: Bool) -> String {
        showsConstant ? (constantText ?? levelText) : levelText
    }

    static func formatConstant(_ value: Double?) -> String? {
        guard let value, value > 0 else { return nil }
        return String(format: "%.1f", value)
    }
}

enum SongListFilterFacet: Hashable, Sendable {
    case level
    case genre
    case version
}

struct SongListActiveFacetChip: Identifiable, Equatable, Sendable {
    var id: SongListFilterFacet { facet }
    let facet: SongListFilterFacet
    let label: String
}

enum SongListSortPreset: CaseIterable, Identifiable, Sendable {
    case constant
    case level
    case score
    case bpm
    case release

    var id: Self { self }

    /// Menu title.
    var title: String {
        switch self {
        case .constant: return "定数（高→低）"
        case .level: return "等级（高→低）"
        case .score: return "成绩（高→低）"
        case .bpm: return "BPM（高→低）"
        case .release: return "发布时间（新→旧）"
        }
    }

    var sortKey: CFQSortKey {
        switch self {
        case .constant: return .constant
        case .level: return .level
        case .score: return .score
        case .bpm: return .bpm
        case .release: return .release
        }
    }
}

struct SongListChartTypeTag: Equatable, Sendable {
    let text: String
    let isDX: Bool
}

enum SongListLogic {
    static let maimaiShortDifficultyNames = ["BAS", "ADV", "EXP", "MAS", "Re:M"]
    static let chunithmShortDifficultyNames = ["BAS", "ADV", "EXP", "MAS", "ULT"]

    static func difficultyShortNames(isMaimai: Bool) -> [String] {
        isMaimai ? maimaiShortDifficultyNames : chunithmShortDifficultyNames
    }

    static func difficultyShortName(for levelIndex: Int, isMaimai: Bool) -> String {
        let names = difficultyShortNames(isMaimai: isMaimai)
        return names[orNil: levelIndex] ?? names[orNil: 3] ?? "MAS"
    }

    // MARK: - Pre-indexing Helpers

    static func buildMaimaiBestMap(best: [UserMaimaiBestScoreEntry]) -> [Int: [Int: SongListBestSummary]] {
        var result: [Int: [Int: SongListBestSummary]] = [:]
        for entry in best {
            let musicId = entry.associatedSong?.musicId ?? entry.musicId
            guard musicId > 0 else { continue }
            let summary = SongListBestSummary.maimai(achievements: entry.achievements, grade: entry.rateString)
            if let existing = result[musicId]?[entry.levelIndex], existing.numericScore >= summary.numericScore {
                continue
            }
            result[musicId, default: [:]][entry.levelIndex] = summary
        }
        return result
    }

    static func buildChunithmBestMap(best: [UserChunithmBestScoreEntry]) -> [Int: [Int: SongListBestSummary]] {
        var result: [Int: [Int: SongListBestSummary]] = [:]
        for entry in best {
            let musicId = entry.associatedSong?.musicID ?? entry.musicId
            guard musicId > 0 else { continue }
            let summary = SongListBestSummary.chunithm(score: entry.score, grade: entry.grade)
            if let existing = result[musicId]?[entry.levelIndex], existing.numericScore >= summary.numericScore {
                continue
            }
            result[musicId, default: [:]][entry.levelIndex] = summary
        }
        return result
    }

    static func buildFavSet(favList: String) -> Set<String> {
        Set(
            favList
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        )
    }

    // MARK: - Search Debounce

    static let searchDebounceNanoseconds: UInt64 = 220_000_000

    /// Clearing the search refreshes immediately; typing waits for a pause.
    static func searchDebounceDelay(for text: String) -> UInt64 {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0 : searchDebounceNanoseconds
    }

    /// The filter trims the query, so only a change of the trimmed text needs a refresh
    /// (this also keeps `onSubmit` from repeating a refresh the debounce already did).
    static func searchNeedsRefresh(applied: String, new: String) -> Bool {
        applied.trimmingCharacters(in: .whitespacesAndNewlines) != new.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Filter State & Quick Bar Chips

    static func activeFilterCount(option: SongListFilterOptions, isMaimai: Bool) -> Int {
        var count = 0
        if !option.levelSelection.isEmpty { count += 1 }
        if !option.genreSelection.isEmpty { count += 1 }
        if !option.versionSelection.isEmpty { count += 1 }
        // The default sort (release, newest first) is the baseline and not an active filter.
        let defaults = SongListFilterOptions()
        if option.sortEnabled,
           option.sortBy != defaults.sortBy || option.sortOrientation != defaults.sortOrientation {
            count += 1
        }
        if option.hideNotPlayed { count += 1 }
        if option.onlyShowLoved { count += 1 }
        if isMaimai ? !option.hideUtage : !option.hideWorldsEnd { count += 1 }
        return count
    }

    static func isFilterOrSearchActive(
        option: SongListFilterOptions,
        searchText: String,
        isMaimai: Bool
    ) -> Bool {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.isEmpty || activeFilterCount(option: option, isMaimai: isMaimai) > 0
    }

    static func sortChipLabel(option: SongListFilterOptions, isMaimai: Bool) -> String {
        guard option.sortEnabled else { return "排序" }
        if option.sortOrientation == .random { return "乱序" }
        let arrow = option.sortOrientation == .descent ? "↓" : "↑"
        if option.sortBy == .bpm {
            return "BPM \(arrow)"
        }
        if option.sortBy == .release {
            return "发布时间 \(arrow)"
        }
        let diffShort = difficultyShortName(for: option.sortDifficulty, isMaimai: isMaimai)
        return "\(diffShort) \(option.sortBy.rawValue)\(arrow)"
    }

    /// Whether the option currently asks for a shuffled order.
    static func isShuffleActive(_ option: SongListFilterOptions) -> Bool {
        option.sortEnabled && option.sortOrientation == .random
    }

    /// Applies a quick sort preset. Keeps the currently chosen target difficulty (default Master).
    static func apply(preset: SongListSortPreset, to option: inout SongListFilterOptions) {
        option.sortEnabled = true
        option.sortOrientation = .descent
        option.sortBy = preset.sortKey
    }

    static func disableSort(_ option: inout SongListFilterOptions) {
        option.sortEnabled = false
    }

    /// The preset that matches the current option exactly, if any (used for the menu checkmark).
    static func currentPreset(of option: SongListFilterOptions) -> SongListSortPreset? {
        guard option.sortEnabled, option.sortOrientation == .descent else { return nil }
        return SongListSortPreset.allCases.first { $0.sortKey == option.sortBy }
    }

    static func availableSortPresets(
        for option: SongListFilterOptions,
        hasScores: Bool = true
    ) -> [SongListSortPreset] {
        SongListSortPreset.allCases.filter { preset in
            switch preset {
            case .level:
                return option.levelSelection.count != 1
            case .score:
                return hasScores
            case .constant, .bpm, .release:
                return true
            }
        }
    }

    static func activeFacetChips(from option: SongListFilterOptions) -> [SongListActiveFacetChip] {
        var chips: [SongListActiveFacetChip] = []
        if !option.levelSelection.isEmpty {
            let label: String
            if option.levelSelection.count <= 2 {
                label = "等级 \(option.levelSelection.joined(separator: "·"))"
            } else {
                label = "等级 \(option.levelSelection[0]) 等\(option.levelSelection.count)项"
            }
            chips.append(SongListActiveFacetChip(facet: .level, label: label))
        }
        if !option.genreSelection.isEmpty {
            let label = option.genreSelection.count == 1
                ? option.genreSelection[0]
                : "分类 · \(option.genreSelection.count)"
            chips.append(SongListActiveFacetChip(facet: .genre, label: label))
        }
        if !option.versionSelection.isEmpty {
            let label = option.versionSelection.count == 1
                ? option.versionSelection[0]
                : "版本 · \(option.versionSelection.count)"
            chips.append(SongListActiveFacetChip(facet: .version, label: label))
        }
        return chips
    }

    static func clearFacet(_ facet: SongListFilterFacet, in option: inout SongListFilterOptions) {
        switch facet {
        case .level:
            option.levelSelection.removeAll()
        case .genre:
            option.genreSelection.removeAll()
        case .version:
            option.versionSelection.removeAll()
        }
    }

    // MARK: - Row Display Helpers

    /// Difficulty chip to highlight. Not shown for song-level sorts (BPM / release) or shuffle (no target chart).
    static func highlightedDifficultyIndex(option: SongListFilterOptions) -> Int? {
        guard option.sortEnabled,
              option.sortBy != .bpm,
              option.sortBy != .release,
              option.sortOrientation != .random else { return nil }
        return option.sortDifficulty
    }

    /// Difficulty to open the detail page with: the highlighted chart, but only when the song has it.
    static func detailInitialLevelIndex(option: SongListFilterOptions, chartExists: Bool) -> Int? {
        guard chartExists else { return nil }
        return highlightedDifficultyIndex(option: option)
    }

    static let missingChartMetricText = "无此难度"

    static func rowMetric(
        option: SongListFilterOptions,
        bestSummary: SongListBestSummary?,
        constant: Double,
        bpm: Int,
        chartExists: Bool = true,
        releaseVersionTitle: String? = nil
    ) -> SongListRowMetric? {
        guard option.sortEnabled, option.sortOrientation != .random else { return nil }
        switch option.sortBy {
        case .bpm:
            guard bpm > 0 else { return nil }
            return SongListRowMetric(text: "BPM \(bpm)", isMuted: false)
        case .release:
            guard option.sortOrientation == .ascent,
                  let title = releaseVersionTitle,
                  !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return nil
            }
            return SongListRowMetric(text: title, isMuted: false)
        case .level, .constant, .score:
            guard chartExists else {
                return SongListRowMetric(text: missingChartMetricText, isMuted: true)
            }
            switch option.sortBy {
            case .constant:
                guard constant > 0 else { return nil }
                return SongListRowMetric(text: String(format: "%.1f", constant), isMuted: false)
            case .score:
                if let bestSummary {
                    return SongListRowMetric(text: bestSummary.formattedScore, isMuted: false)
                }
                return SongListRowMetric(text: "未游玩", isMuted: true)
            default:
                return nil
            }
        }
    }

    static func rowGradeBadgeText(
        option: SongListFilterOptions,
        bestSummary: SongListBestSummary?
    ) -> String? {
        guard option.sortEnabled,
              option.sortOrientation != .random,
              option.sortBy == .score,
              let bestSummary,
              !bestSummary.grade.isEmpty else {
            return nil
        }
        return bestSummary.grade
    }

    static func maimaiChartTypeTag(
        for song: MaimaiSongData,
        duplicateTitles: Set<String>
    ) -> SongListChartTypeTag? {
        guard duplicateTitles.contains(song.title) else { return nil }
        let normalized = song.type.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !normalized.isEmpty else { return nil }
        switch normalized {
        case "DX":
            return SongListChartTypeTag(text: "DX", isDX: true)
        case "SD":
            return SongListChartTypeTag(text: "标准", isDX: false)
        default:
            return SongListChartTypeTag(text: normalized, isDX: false)
        }
    }

    static func maimaiDifficultyBadges(for song: MaimaiSongData) -> [SongListDifficultyBadge] {
        var badges: [SongListDifficultyBadge] = []
        let upper = min(song.level.count, 5)
        for index in 0..<upper {
            let trimmed = song.level[index].trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, trimmed != "0" else { continue }
            badges.append(SongListDifficultyBadge(
                levelIndex: index,
                levelText: trimmed,
                constantText: SongListDifficultyBadge.formatConstant(song.constants[orNil: index])
            ))
        }
        return badges
    }

    static func chunithmDifficultyBadges(for song: ChunithmMusicData) -> [SongListDifficultyBadge] {
        var badges: [SongListDifficultyBadge] = []
        for index in 0...4 {
            let chart = song.charts.getChartFromIndex(index)
            let trimmed = chart.level.trimmingCharacters(in: .whitespacesAndNewlines)
            guard chart.enabled, !trimmed.isEmpty, trimmed != "0" else { continue }
            badges.append(SongListDifficultyBadge(
                levelIndex: index,
                levelText: trimmed,
                constantText: SongListDifficultyBadge.formatConstant(chart.constant)
            ))
        }
        return badges
    }

    static func maimaiSpecialBadgeText(for song: MaimaiSongData) -> String? {
        guard song.basicInfo.genre == "宴会場" else { return nil }
        let level = song.level
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty && $0 != "0" }
        if let level {
            return "宴会场 · \(level)"
        }
        return "宴会场"
    }

    static func chunithmSpecialBadgeText(for song: ChunithmMusicData) -> String? {
        guard song.charts.worldsend.enabled || song.musicID >= 8000 else { return nil }
        let we = song.charts.worldsend
        let typeText = (we.wetype ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let starText = we.wediff > 0 ? "★\(we.wediff)" : ""
        let detail = [typeText, starText].filter { !$0.isEmpty }.joined(separator: " ")
        if !detail.isEmpty {
            return "WORLD'S END · \(detail)"
        }
        let fallback = we.level.trimmingCharacters(in: .whitespacesAndNewlines)
        return fallback.isEmpty ? "WORLD'S END" : "WORLD'S END · \(fallback)"
    }

    // MARK: - Fallback Filter Option Extractors

    static func maimaiLevelOptions(preferred: [String], songs: [MaimaiSongData]) -> [String] {
        guard preferred.isEmpty else { return preferred }
        return CFQPersistentData.levelList(of: songs)
    }

    static func chunithmLevelOptions(preferred: [String], musics: [ChunithmMusicData]) -> [String] {
        guard preferred.isEmpty else { return preferred }
        return musics
            .flatMap { music in
                music.charts.enumerated
                    .filter(\.enabled)
                    .map { $0.level.trimmingCharacters(in: .whitespacesAndNewlines) }
            }
            .unique
            .filter { !$0.isEmpty && $0 != "0" }
            .sorted { levelToDigit(level: $0) < levelToDigit(level: $1) }
    }

    static func chunithmGenreOptions(preferred: [String], musics: [ChunithmMusicData]) -> [String] {
        guard preferred.isEmpty else { return preferred }
        return musics.map(\.genre).filter { !$0.isEmpty }.unique
    }

    static func chunithmVersionOptions(preferred: [String], musics: [ChunithmMusicData]) -> [String] {
        guard preferred.isEmpty else { return preferred }
        return musics.map(\.from).filter { !$0.isEmpty }.unique
    }
}

// MARK: - Source Change Detection

/// Array comparison with an O(1) fast path when both arrays share the same buffer
/// (the common case: nothing was replaced), falling back to element-wise comparison.
func sourceArraysEqual<T>(_ lhs: [T], _ rhs: [T], by isEqual: (T, T) -> Bool) -> Bool {
    guard lhs.count == rhs.count else { return false }
    if lhs.isEmpty { return true }
    let sameBuffer = lhs.withUnsafeBufferPointer { l in
        rhs.withUnsafeBufferPointer { r in l.baseAddress == r.baseAddress }
    }
    if sameBuffer { return true }
    for index in lhs.indices where !isEqual(lhs[index], rhs[index]) {
        return false
    }
    return true
}

extension MaimaiSongData {
    /// Full content comparison. `==` only compares `musicId`, so it cannot detect edits.
    func contentEquals(_ other: MaimaiSongData) -> Bool {
        musicId == other.musicId && title == other.title && type == other.type
            && constants == other.constants && level == other.level && charts == other.charts
            && coverId == other.coverId && basicInfo == other.basicInfo
    }
}

extension ChunithmMusicData {
    /// Full content comparison. `==` only compares `musicID`, so it cannot detect edits.
    func contentEquals(_ other: ChunithmMusicData) -> Bool {
        musicID == other.musicID && title == other.title && artist == other.artist
            && genre == other.genre && bpm == other.bpm && from == other.from && charts == other.charts
    }
}

/// Everything the song list derives its state from. Stores the source arrays themselves so that
/// same-count edits are detected without relying on element counts.
struct SongListSourceSnapshot: Equatable {
    var chuMusics: [ChunithmMusicData]
    var chuBest: [UserChunithmBestScoreEntry]
    var maiSongs: [MaimaiSongData]
    var maiBest: [UserMaimaiBestScoreEntry]
    var versionList: [MaimaiVersionData]
    var genreList: [MaimaiGenreData]
    var chuFavList: String
    var maiFavList: String

    func libraryEquals(_ other: SongListSourceSnapshot) -> Bool {
        sourceArraysEqual(chuMusics, other.chuMusics) { $0.contentEquals($1) }
            && sourceArraysEqual(maiSongs, other.maiSongs) { $0.contentEquals($1) }
            && sourceArraysEqual(versionList, other.versionList, by: ==)
            && sourceArraysEqual(genreList, other.genreList, by: ==)
    }

    static func == (lhs: SongListSourceSnapshot, rhs: SongListSourceSnapshot) -> Bool {
        SongListSourceChange.diff(old: lhs, new: rhs).isEmpty
    }
}

enum SongListSourceChange {
    enum Kind: Hashable, Sendable {
        case library
        case scores
        case favorites
    }

    static func diff(old: SongListSourceSnapshot?, new: SongListSourceSnapshot) -> Set<Kind> {
        guard let old else { return [.library, .scores, .favorites] }
        var kinds = Set<Kind>()
        if !old.libraryEquals(new) { kinds.insert(.library) }
        if !sourceArraysEqual(old.chuBest, new.chuBest, by: ==)
            || !sourceArraysEqual(old.maiBest, new.maiBest, by: ==) {
            kinds.insert(.scores)
        }
        if old.chuFavList != new.chuFavList || old.maiFavList != new.maiFavList {
            kinds.insert(.favorites)
        }
        return kinds
    }

    /// Library and score changes always change the visible list; favorites only matter while
    /// the "loved only" filter is on.
    static func needsListRebuild(_ kinds: Set<Kind>, onlyShowLoved: Bool) -> Bool {
        kinds.contains(.library) || kinds.contains(.scores) || (kinds.contains(.favorites) && onlyShowLoved)
    }
}

// MARK: - Hidden Special Charts (Utage / World's End)

extension SongListLogic {
    /// Whether the option hides this game's special charts.
    static func hidesSpecialCharts(option: SongListFilterOptions, isMaimai: Bool) -> Bool {
        isMaimai ? option.hideUtage : option.hideWorldsEnd
    }

    /// How many results the hide switch removes: `countWithSpecialShown - resultCount` while the switch is on,
    /// else 0. A positive value means turning the switch off would add results.
    static func hiddenSpecialCount(
        option: SongListFilterOptions,
        isMaimai: Bool,
        resultCount: Int,
        countWithSpecialShown: Int
    ) -> Int {
        guard hidesSpecialCharts(option: option, isMaimai: isMaimai) else { return 0 }
        return max(0, countWithSpecialShown - resultCount)
    }

    /// True when the user picked a facet that can only match special charts (Utage genre, special level).
    static func selectionTargetsSpecialCharts(
        option: SongListFilterOptions,
        isMaimai: Bool,
        utageGenreTitle: String? = nil
    ) -> Bool {
        if isMaimai {
            let genreHit = option.genreSelection.contains { $0 == "宴会場" || $0 == "宴会场" || $0 == utageGenreTitle }
            let levelHit = option.levelSelection.contains { $0.contains("?") || $0.contains("？") }
            return genreHit || levelHit
        }
        return option.levelSelection.contains { $0.contains("⭐️") || $0.contains("★") || $0.uppercased().contains("WORLD") }
    }

    static func specialChartName(isMaimai: Bool) -> String {
        isMaimai ? "宴会场" : "World's End"
    }

    static func showSpecialChartsActionTitle(isMaimai: Bool) -> String {
        isMaimai ? "显示宴会场谱面" : "显示 World's End 谱面"
    }

    static func hiddenSpecialHeaderText(count: Int, isMaimai: Bool) -> String {
        "已隐藏 \(count) 首\(specialChartName(isMaimai: isMaimai))谱面"
    }
}

// MARK: - Match Count Memo

/// Memoizes preview match counts by normalized options, so changing only sort fields never rescans the library.
struct SongListMatchCountMemo {
    private var storage: [SongListFilterOptions: Int] = [:]

    /// Drop everything when the underlying data (library, scores, favorites, search text) changes.
    mutating func invalidate() {
        storage.removeAll()
    }

    mutating func count(for option: SongListFilterOptions, compute: (SongListFilterOptions) -> Int) -> Int {
        let key = SongListFilter.normalizedForCounting(option)
        if let cached = storage[key] { return cached }
        let value = compute(key)
        storage[key] = value
        return value
    }
}
