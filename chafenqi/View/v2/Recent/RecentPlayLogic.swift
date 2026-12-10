//
//  RecentPlayLogic.swift
//  chafenqi
//
//  Created for chafenqi iOS 17 recent play redesign.
//

import Foundation

// MARK: - Filter

struct RecentPlayFilter: Equatable, Sendable {
    var query: String = ""
    var onlyNewRecord: Bool = false
    var onlyFullComboOrBetter: Bool = false
    var difficultyLevelIndex: Int? = nil

    /// Filter value for World's End records. Their `levelIndex` is 4 (same as Ultima), so the
    /// filter uses its own value and `matches(chunithm:)` maps WE records to it.
    static let chunithmWorldsEndIndex = 5

    static let searchPrompt = "搜索曲名、曲师或曲目编号"

    enum EmptyResultAction: Equatable, Sendable {
        case clearSearch
        case resetFilters
    }

    /// Buttons offered when nothing matches: only the conditions that are actually set.
    var emptyResultActions: [EmptyResultAction] {
        var actions: [EmptyResultAction] = []
        if !trimmedQuery.isEmpty { actions.append(.clearSearch) }
        if isActive { actions.append(.resetFilters) }
        return actions
    }

    mutating func clearSearch() {
        query = ""
    }

    var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var isActive: Bool {
        onlyNewRecord || onlyFullComboOrBetter || difficultyLevelIndex != nil
    }

    var hasAnyCondition: Bool {
        isActive || !trimmedQuery.isEmpty
    }

    mutating func resetFilters() {
        onlyNewRecord = false
        onlyFullComboOrBetter = false
        difficultyLevelIndex = nil
    }

    mutating func resetAll() {
        query = ""
        resetFilters()
    }

    func matches(maimai entry: UserMaimaiRecentScoreEntry) -> Bool {
        if onlyNewRecord && !entry.newRecord {
            return false
        }
        if onlyFullComboOrBetter {
            let badge = SongDetailLogic.maimaiJudgeBadgeText(from: entry.judgeStatus)
            guard let badge, ["FC", "FC+", "AP", "AP+"].contains(badge) else {
                return false
            }
        }
        if let difficultyLevelIndex, entry.levelIndex != difficultyLevelIndex {
            return false
        }
        return matchesText(
            title: entry.associatedSong?.title ?? "",
            artist: entry.associatedSong?.basicInfo.artist ?? "",
            musicId: entry.musicId
        )
    }

    func matches(chunithm entry: UserChunithmRecentScoreEntry) -> Bool {
        if onlyNewRecord && !entry.newRecord {
            return false
        }
        if onlyFullComboOrBetter {
            let badge = SongDetailLogic.chunithmJudgeBadgeText(from: entry.judgeStatus, compact: true)
            guard let badge, ["FC", "AJ", "AJC"].contains(badge) else {
                return false
            }
        }
        if let difficultyLevelIndex {
            let entryIndex = CFQData.Chunithm.isWorldsEnd(difficulty: entry.difficulty)
                ? Self.chunithmWorldsEndIndex
                : entry.levelIndex
            if entryIndex != difficultyLevelIndex { return false }
        }
        return matchesText(
            title: entry.associatedSong?.title ?? "",
            artist: entry.associatedSong?.artist ?? "",
            musicId: entry.musicId
        )
    }

    private func matchesText(title: String, artist: String, musicId: Int) -> Bool {
        let q = trimmedQuery
        guard !q.isEmpty else { return true }
        if title.localizedCaseInsensitiveContains(q) || artist.localizedCaseInsensitiveContains(q) {
            return true
        }
        // "123" or "#123" matches the music id shown as "曲目 #123".
        let digits = q.hasPrefix("#")
            ? String(q.dropFirst()).trimmingCharacters(in: .whitespaces)
            : q
        if !digits.isEmpty, digits.allSatisfy(\.isASCII), digits.allSatisfy(\.isNumber), let id = Int(digits) {
            return id == musicId
        }
        return false
    }
}

// MARK: - List Row & Section Models

enum RecentRowStatusStyle: Equatable, Sendable {
    case judge
    case sync
}

struct RecentListRowItem<Entry>: Identifiable {
    let id: String
    let entry: Entry
    let title: String
    let artist: String
    let coverURL: URL?
    let levelIndex: Int
    let difficultyBadgeText: String
    let showDuplicateDXBadge: Bool
    let timeText: String
    let scoreText: String
    let isNewRecord: Bool
    let gradeText: String
    let statusBadgeText: String?
    let statusBadgeStyle: RecentRowStatusStyle
    /// Both are kept so VoiceOver can read judge and sync/chain even though the row shows one badge.
    var judgeText: String? = nil
    var syncText: String? = nil

    var accessibilitySummary: String {
        var parts = [title]
        if !artist.isEmpty { parts.append(artist) }
        parts.append(difficultyBadgeText)
        if !timeText.isEmpty { parts.append(timeText) }
        parts.append(scoreText)
        if isNewRecord { parts.append("新纪录") }
        if !gradeText.isEmpty { parts.append(gradeText) }
        if let judgeText { parts.append(judgeText) }
        if let syncText { parts.append(syncText) }
        return parts.joined(separator: "，")
    }
}

struct RecentSessionSection<Entry>: Identifiable {
    let id: Date
    let title: String
    let totalCountInDay: Int
    var items: [RecentListRowItem<Entry>]

    /// Header as of build time. Views use `dynamicHeaderText` so "今天/昨天" follows the clock.
    var headerText: String {
        "\(title) · \(countText)"
    }

    var countText: String { "\(totalCountInDay) 首" }

    func dynamicTitleText(now: Date, calendar: Calendar = .current) -> String {
        RecentPlayLogic.sessionDayTitle(for: id, now: now, calendar: calendar)
    }

    func dynamicHeaderText(now: Date, calendar: Calendar = .current) -> String {
        "\(dynamicTitleText(now: now, calendar: calendar)) · \(countText)"
    }
}

// MARK: - Maimai Judge & Companion Summaries

enum MaimaiJudgeColumn: Int, CaseIterable, Equatable, Sendable {
    case critical = 0
    case perfect = 1
    case great = 2
    case good = 3
    case miss = 4

    var headerTitle: String {
        switch self {
        case .critical: return "C.PERF"
        case .perfect: return "PERF"
        case .great: return "GREAT"
        case .good: return "GOOD"
        case .miss: return "MISS"
        }
    }
}

enum MaimaiJudgeNoteKind: Int, CaseIterable, Equatable, Sendable {
    case tap = 0
    case hold = 1
    case slide = 2
    case touch = 3
    case brk = 4

    var title: String {
        switch self {
        case .tap: return "Tap"
        case .hold: return "Hold"
        case .slide: return "Slide"
        case .touch: return "Touch"
        case .brk: return "Break"
        }
    }
}

struct MaimaiJudgeCell: Identifiable, Equatable, Sendable {
    var id: Int { column.rawValue }

    let column: MaimaiJudgeColumn
    let count: Int?
    let lossText: String?

    var displayCount: String {
        count.map(String.init) ?? "-"
    }

    var isZeroOrEmpty: Bool {
        count == nil || count == 0
    }
}

struct MaimaiJudgeRow: Identifiable, Equatable, Sendable {
    var id: Int { kind.rawValue }

    let kind: MaimaiJudgeNoteKind
    let cells: [MaimaiJudgeCell]
}

struct MaimaiMaxComboInfo: Equatable, Sendable {
    let current: Int?
    let total: Int?
    let isFullCombo: Bool
    let displayText: String

    init(raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.split(separator: "/", omittingEmptySubsequences: false)
        if parts.count == 2,
           let cur = Int(parts[0].trimmingCharacters(in: .whitespacesAndNewlines)),
           let tot = Int(parts[1].trimmingCharacters(in: .whitespacesAndNewlines)) {
            self.current = cur
            self.total = tot
            self.isFullCombo = cur > 0 && cur == tot
            self.displayText = "\(cur) / \(tot)"
        } else {
            self.current = nil
            self.total = nil
            self.isFullCombo = false
            self.displayText = RecentPlayLogic.isPlaceholderText(trimmed) ? "-" : trimmed
        }
    }
}

struct MaimaiRecentJudgeSummary: Equatable, Sendable {
    let rows: [MaimaiJudgeRow]
    let hasAnyLossData: Bool
    let maxCombo: MaimaiMaxComboInfo
    let dxScoreSummary: MaimaiDXScoreSummary?
    let rawDXScore: Int

    init(entry: UserMaimaiRecentScoreEntry, chart: MaimaiSongData.MaimaiSongChartData?) {
        let weights = Self.resolveWeights(from: chart?.notes ?? [])

        let touchParsed = Self.parseCells(rawValues: entry.noteTouch, kind: .touch, weights: weights)
        let showTouch = entry.type.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() == "DX"
            || touchParsed.contains(where: { $0.count != nil })

        var builtRows: [MaimaiJudgeRow] = [
            MaimaiJudgeRow(kind: .tap, cells: Self.parseCells(rawValues: entry.noteTap, kind: .tap, weights: weights)),
            MaimaiJudgeRow(kind: .hold, cells: Self.parseCells(rawValues: entry.noteHold, kind: .hold, weights: weights)),
            MaimaiJudgeRow(kind: .slide, cells: Self.parseCells(rawValues: entry.noteSlide, kind: .slide, weights: weights))
        ]
        if showTouch {
            builtRows.append(MaimaiJudgeRow(kind: .touch, cells: touchParsed))
        }
        builtRows.append(MaimaiJudgeRow(kind: .brk, cells: Self.parseCells(rawValues: entry.noteBreak, kind: .brk, weights: weights)))

        self.rows = builtRows
        self.hasAnyLossData = builtRows.contains { row in
            row.cells.contains { $0.lossText != nil }
        }
        self.maxCombo = MaimaiMaxComboInfo(raw: entry.maxCombo)
        self.dxScoreSummary = MaimaiDXScoreSummary(dxScore: entry.dxScore, notes: chart?.notes ?? [])
        self.rawDXScore = entry.dxScore
    }

    private struct LossWeights {
        let nor: Double
        let br: Double
        let hasBreak: Bool
    }

    private static func resolveWeights(from notes: [Int]) -> LossWeights? {
        guard notes.count >= 5 else { return nil }
        let tap = notes[0]
        let hold = notes[1]
        let slide = notes[2]
        let touch = notes[3]
        let brk = notes[4]
        let rawWeight = tap + 2 * hold + 3 * slide + touch + 5 * brk
        guard rawWeight > 0 else { return nil }
        let nor = 100.0 / Double(rawWeight)
        let br = brk > 0 ? 1.0 / Double(brk) : 0.0
        return LossWeights(nor: nor, br: br, hasBreak: brk > 0)
    }

    private static func parseCells(
        rawValues: [String],
        kind: MaimaiJudgeNoteKind,
        weights: LossWeights?
    ) -> [MaimaiJudgeCell] {
        MaimaiJudgeColumn.allCases.map { column in
            let count = parseCount(rawValues[orNil: column.rawValue])
            let lossText = formatLoss(kind: kind, column: column, count: count, weights: weights)
            return MaimaiJudgeCell(column: column, count: count, lossText: lossText)
        }
    }

    private static func parseCount(_ raw: String?) -> Int? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !RecentPlayLogic.isPlaceholderText(trimmed) else { return nil }
        return Int(trimmed)
    }

    private static func formatLoss(
        kind: MaimaiJudgeNoteKind,
        column: MaimaiJudgeColumn,
        count: Int?,
        weights: LossWeights?
    ) -> String? {
        guard let weights, let count, count > 0 else { return nil }
        let c = Double(count)
        let nor = weights.nor
        let br = weights.br

        switch kind {
        case .tap, .touch:
            switch column {
            case .great: return String(format: "-%.2f%%", c * nor * 0.2)
            case .good: return String(format: "-%.2f%%", c * nor * 0.5)
            case .miss: return String(format: "-%.2f%%", c * nor * 1.0)
            case .critical, .perfect: return nil
            }
        case .hold:
            switch column {
            case .great: return String(format: "-%.2f%%", c * nor * 0.4)
            case .good: return String(format: "-%.2f%%", c * nor * 1.0)
            case .miss: return String(format: "-%.2f%%", c * nor * 2.0)
            case .critical, .perfect: return nil
            }
        case .slide:
            switch column {
            case .great: return String(format: "-%.2f%%", c * nor * 0.6)
            case .good: return String(format: "-%.2f%%", c * nor * 1.5)
            case .miss: return String(format: "-%.2f%%", c * nor * 3.0)
            case .critical, .perfect: return nil
            }
        case .brk:
            guard weights.hasBreak else { return nil }
            switch column {
            case .critical: return nil
            case .perfect: return String(format: "~-%.2f%%", c * br * 0.25)
            case .great: return String(format: "~-%.2f%%", c * (br * 0.6 + nor))
            case .good: return String(format: "-%.2f%%", c * (br * 0.7 + nor * 3.0))
            case .miss: return String(format: "-%.2f%%", c * (br + nor * 5.0))
            }
        }
    }
}

struct MaimaiSyncCompanionSummary: Equatable, Sendable {
    let players: [String]
    let maxSyncText: String?

    init?(entry: UserMaimaiRecentScoreEntry) {
        let filteredPlayers = entry.players.compactMap { raw -> String? in
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            return RecentPlayLogic.isPlaceholderText(trimmed) ? nil : trimmed
        }
        let parsedSync = Self.parseMaxSync(entry.maxSync)

        guard !filteredPlayers.isEmpty || parsedSync != nil else {
            return nil
        }

        self.players = filteredPlayers
        self.maxSyncText = parsedSync
    }

    private static func parseMaxSync(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !RecentPlayLogic.isPlaceholderText(trimmed) else { return nil }
        let parts = trimmed.split(separator: "/", omittingEmptySubsequences: false)
        if parts.count == 2,
           let left = Int(parts[0].trimmingCharacters(in: .whitespacesAndNewlines)),
           let right = Int(parts[1].trimmingCharacters(in: .whitespacesAndNewlines)) {
            if left == 0 && right == 0 {
                return nil
            }
            return "\(left) / \(right)"
        }
        return trimmed
    }
}

// MARK: - Chunithm Judge Summary

enum ChunithmJudgeKind: Int, CaseIterable, Equatable, Sendable {
    case critical = 0
    case justice = 1
    case attack = 2
    case miss = 3

    var shortTitle: String {
        switch self {
        case .critical: return "J.CRITICAL"
        case .justice: return "JUSTICE"
        case .attack: return "ATTACK"
        case .miss: return "MISS"
        }
    }

    var title: String {
        switch self {
        case .critical: return "JUSTICE CRITICAL"
        case .justice: return "JUSTICE"
        case .attack: return "ATTACK"
        case .miss: return "MISS"
        }
    }
}

struct ChunithmJudgeSegment: Identifiable, Equatable, Sendable {
    var id: Int { kind.rawValue }

    let kind: ChunithmJudgeKind
    let count: Int
    let ratio: Double
    let lossPoints: Int?
    let lossText: String?
}

struct ChunithmNoteAccuracyItem: Identifiable, Equatable, Sendable {
    var id: String { label }

    let label: String
    let valueText: String
}

struct ChunithmRecentJudgeSummary: Equatable, Sendable {
    let totalNotes: Int
    let segments: [ChunithmJudgeSegment]
    let noteAccuracies: [ChunithmNoteAccuracyItem]

    init(entry: UserChunithmRecentScoreEntry) {
        let c = max(0, entry.judgeCritical)
        let j = max(0, entry.judgeJustice)
        let a = max(0, entry.judgeAttack)
        let m = max(0, entry.judgeMiss)
        let total = c + j + a + m
        self.totalNotes = total

        let tolerance = ChunithmChartToleranceSummary(entry: entry)

        func makeSegment(kind: ChunithmJudgeKind, count: Int, unitLoss: Double?) -> ChunithmJudgeSegment {
            let ratio = total > 0 ? Double(count) / Double(total) : 0.0
            let lossPoints: Int?
            let lossText: String?
            if count > 0, let unitLoss {
                let pts = Int((unitLoss * Double(count)).rounded())
                lossPoints = pts
                lossText = "-\(SongDetailLogic.formatChunithmScore(pts))"
            } else {
                lossPoints = nil
                lossText = nil
            }
            return ChunithmJudgeSegment(
                kind: kind,
                count: count,
                ratio: ratio,
                lossPoints: lossPoints,
                lossText: lossText
            )
        }

        self.segments = [
            makeSegment(kind: .critical, count: c, unitLoss: nil),
            makeSegment(kind: .justice, count: j, unitLoss: tolerance?.justiceLoss),
            makeSegment(kind: .attack, count: a, unitLoss: tolerance?.attackLoss),
            makeSegment(kind: .miss, count: m, unitLoss: tolerance?.missLoss)
        ]

        func cleanAccuracy(_ raw: String) -> String {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "-" : trimmed
        }

        self.noteAccuracies = [
            ChunithmNoteAccuracyItem(label: "TAP", valueText: cleanAccuracy(entry.noteTap)),
            ChunithmNoteAccuracyItem(label: "HOLD", valueText: cleanAccuracy(entry.noteHold)),
            ChunithmNoteAccuracyItem(label: "SLIDE", valueText: cleanAccuracy(entry.noteSlide)),
            ChunithmNoteAccuracyItem(label: "AIR", valueText: cleanAccuracy(entry.noteAir)),
            ChunithmNoteAccuracyItem(label: "FLICK", valueText: cleanAccuracy(entry.noteFlick))
        ]
    }
}

// MARK: - RecentPlayLogic

private final class TimeoutGate: @unchecked Sendable {
    private let lock = NSLock()
    private var finished = false

    /// True for the first caller only.
    func claim() -> Bool {
        lock.withLock {
            if finished { return false }
            finished = true
            return true
        }
    }
}

enum RecentPlayLogic {
    private static let formatterLock = NSLock()
    private static var timeFormattersByTimeZone: [String: DateFormatter] = [:]

    private static let maimaiShortNames = ["BAS", "ADV", "EXP", "MAS", "Re:M"]
    private static let maimaiFullNames = ["Basic", "Advanced", "Expert", "Master", "Re:Master"]
    private static let chunithmShortNames = ["BAS", "ADV", "EXP", "MAS", "ULT", "WE"]
    private static let chunithmFullNames = ["Basic", "Advanced", "Expert", "Master", "Ultima", "World's End"]

    static func isPlaceholderText(_ trimmedText: String) -> Bool {
        trimmedText.isEmpty || trimmedText == "-" || trimmedText == "―" || trimmedText == "—"
    }

    static func duplicateMaimaiTitles(in songList: [MaimaiSongData]) -> Set<String> {
        var seen = Set<String>()
        var duplicates = Set<String>()
        for song in songList {
            if !seen.insert(song.title).inserted {
                duplicates.insert(song.title)
            }
        }
        return duplicates
    }

    static func resolveAssociatedMaimaiSong(
        for entry: UserMaimaiRecentScoreEntry,
        in songList: [MaimaiSongData]
    ) -> MaimaiSongData? {
        if let song = entry.associatedSong {
            return song
        }
        let targetType = entry.type.trimmingCharacters(in: .whitespacesAndNewlines)
        if !targetType.isEmpty,
           let exact = songList.first(where: {
               $0.musicId == entry.musicId
               && $0.type.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare(targetType) == .orderedSame
           }) {
            return exact
        }
        return songList.first(where: { $0.musicId == entry.musicId })
    }

    static func resolveAssociatedChunithmSong(
        for entry: UserChunithmRecentScoreEntry,
        in musics: [ChunithmMusicData]
    ) -> ChunithmMusicData? {
        if let song = entry.associatedSong {
            return song
        }
        // Same rule as the association layer: World's End records never fall back to regular songs.
        guard !CFQData.Chunithm.shouldSkipAssociation(difficulty: entry.difficulty, musicId: entry.musicId) else {
            return nil
        }
        return musics.first(where: { $0.musicID == entry.musicId })
    }

    static func isMaimaiDuplicateDX(entry: UserMaimaiRecentScoreEntry, songList: [MaimaiSongData]) -> Bool {
        guard entry.type.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() == "DX" else {
            return false
        }
        guard let title = entry.associatedSong?.title ?? songList.first(where: { $0.musicId == entry.musicId })?.title,
              !title.isEmpty else {
            return false
        }
        var count = 0
        for song in songList where song.title == title {
            count += 1
            if count > 1 { return true }
        }
        return false
    }

    static func timeOnlyText(from timestamp: Int, calendar: Calendar = .current) -> String {
        guard timestamp > 0 else { return "" }
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp))
        let tzID = calendar.timeZone.identifier
        return formatterLock.withLock {
            let formatter: DateFormatter
            if let cached = timeFormattersByTimeZone[tzID] {
                formatter = cached
            } else {
                let created = DateFormatter()
                created.locale = Locale(identifier: "en_US_POSIX")
                created.timeZone = calendar.timeZone
                created.dateFormat = "HH:mm"
                timeFormattersByTimeZone[tzID] = created
                formatter = created
            }
            return formatter.string(from: date)
        }
    }

    static func sessionDayTitle(for date: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        if calendar.isDate(date, inSameDayAs: now) {
            return "今天"
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(date, inSameDayAs: yesterday) {
            return "昨天"
        }
        let year = calendar.component(.year, from: date)
        let currentYear = calendar.component(.year, from: now)
        let month = calendar.component(.month, from: date)
        let day = calendar.component(.day, from: date)
        if year == currentYear {
            return "\(month) 月 \(day) 日"
        }
        return "\(year) 年 \(month) 月 \(day) 日"
    }

    static func maimaiDifficultyOption(for entry: UserMaimaiRecentScoreEntry) -> SongDifficultyOption {
        let levelIndex = entry.levelIndex
        if let song = entry.associatedSong,
           let option = SongDifficultyOption.maimaiOptions(for: song).first(where: { $0.levelIndex == levelIndex }) {
            return option
        }
        if let song = entry.associatedSong {
            let info = SongDifficultyOption.maimaiChartInfo(for: song, levelIndex: levelIndex)
            return SongDifficultyOption(
                levelIndex: levelIndex,
                shortName: maimaiShortNames[orNil: levelIndex] ?? entry.difficulty,
                fullName: maimaiFullNames[orNil: levelIndex] ?? entry.difficulty,
                levelString: info.level,
                constant: info.constant,
                charter: info.charter
            )
        }
        return SongDifficultyOption(
            levelIndex: levelIndex,
            shortName: maimaiShortNames[orNil: levelIndex] ?? entry.difficulty,
            fullName: maimaiFullNames[orNil: levelIndex] ?? entry.difficulty,
            levelString: "",
            constant: 0.0,
            charter: ""
        )
    }

    static func chunithmDifficultyOption(for entry: UserChunithmRecentScoreEntry) -> SongDifficultyOption {
        let levelIndex = entry.levelIndex
        if let song = entry.associatedSong,
           let option = SongDifficultyOption.chunithmOptions(for: song).first(where: { $0.levelIndex == levelIndex }) {
            return option
        }
        if let song = entry.associatedSong {
            let info = SongDifficultyOption.chunithmChartInfo(for: song, levelIndex: levelIndex)
            return SongDifficultyOption(
                levelIndex: levelIndex,
                shortName: chunithmShortNames[orNil: levelIndex] ?? entry.difficulty,
                fullName: chunithmFullNames[orNil: levelIndex] ?? entry.difficulty,
                levelString: info.level,
                constant: info.constant,
                charter: info.charter
            )
        }
        return SongDifficultyOption(
            levelIndex: levelIndex,
            shortName: chunithmShortNames[orNil: levelIndex] ?? entry.difficulty,
            fullName: chunithmFullNames[orNil: levelIndex] ?? entry.difficulty,
            levelString: "",
            constant: 0.0,
            charter: ""
        )
    }

    static func compactDifficultyText(for option: SongDifficultyOption) -> String {
        let value = option.displayValue
        if value.isEmpty || value == "-" {
            return option.shortName
        }
        return "\(option.shortName) \(value)"
    }

    static func maimaiChartTypeTag(for type: String) -> (text: String, isDX: Bool)? {
        let normalized = type.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !normalized.isEmpty else { return nil }
        switch normalized {
        case "DX":
            return ("DX", true)
        case "SD":
            return ("标准", false)
        default:
            return (normalized, false)
        }
    }

    // MARK: - Cover Saving, Preview Availability, Timeouts

    /// Toast content for saving a cover to Photos; success only when the system callback had no error.
    static func coverSaveMessage(error: Error?) -> (isSuccess: Bool, title: String) {
        error == nil ? (true, "已保存") : (false, "保存失败，请检查相册权限")
    }

    enum MaimaiPreviewAvailability: Equatable, Sendable {
        case loading
        case failed
        case loaded([Int])
    }

    enum MaimaiPreviewAction: Equatable, Sendable {
        /// Availability not known yet: the button shows a spinner and does nothing.
        case wait
        /// The availability query failed: tapping retries it.
        case retry
        /// The server confirmed there is no chart for this difficulty.
        case noChart
        case open
    }

    static func maimaiPreviewAction(availability: MaimaiPreviewAvailability, levelIndex: Int) -> MaimaiPreviewAction {
        switch availability {
        case .loading: return .wait
        case .failed: return .retry
        case .loaded(let levels): return levels.contains(levelIndex) ? .open : .noChart
        }
    }

    /// Runs `operation` but gives up waiting after `seconds`. The operation is cancelled on timeout,
    /// and the result is nil even if it ignores cancellation.
    static func awaitWithTimeout<T: Sendable>(
        seconds: TimeInterval,
        operation: @escaping @Sendable () async -> T
    ) async -> T? {
        let gate = TimeoutGate()
        return await withCheckedContinuation { (continuation: CheckedContinuation<T?, Never>) in
            let work = Task {
                let value = await operation()
                if gate.claim() { continuation.resume(returning: value) }
            }
            Task {
                try? await Task.sleep(nanoseconds: UInt64(max(0, seconds) * 1_000_000_000))
                if gate.claim() {
                    work.cancel()
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    static func shareFooterText(nickname: String?, username: String?) -> String {
        let trimmedNickname = nickname?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !trimmedNickname.isEmpty {
            return "查分器 chafenqi · \(trimmedNickname)"
        }
        let trimmedUsername = username?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !trimmedUsername.isEmpty {
            return "查分器 chafenqi · \(trimmedUsername)"
        }
        return "查分器 chafenqi"
    }

    // MARK: - Section Clustering & Pagination

    /// Filters once and caches per-day counts. Rows are produced separately (and incrementally)
    /// with `appendRows`, so paging never rescans or rebuilds earlier rows.
    static func makeIndex<Entry>(
        entries: [Entry],
        matches: (Entry) -> Bool,
        timestampOf: (Entry) -> Int,
        rowKeyOf: (Entry) -> RecentRowKey,
        calendar: Calendar
    ) -> RecentFilteredIndex<Entry> {
        // Occurrence numbers count from the oldest end, so prepending newer records never
        // changes the identity of rows that are already on screen.
        var occurrences = [Int](repeating: 0, count: entries.count)
        var seenKeys: [RecentRowKey: Int] = [:]
        seenKeys.reserveCapacity(entries.count)
        for index in entries.indices.reversed() {
            let key = rowKeyOf(entries[index])
            let next = seenKeys[key, default: 0]
            occurrences[index] = next
            seenKeys[key] = next + 1
        }

        var elements: [RecentFilteredIndex<Entry>.Element] = []
        elements.reserveCapacity(entries.count)
        var dayCounts: [Date: Int] = [:]
        for (index, entry) in entries.enumerated() {
            guard matches(entry) else { continue }
            let ts = timestampOf(entry)
            let dayStart = calendar.startOfDay(for: Date(timeIntervalSince1970: TimeInterval(ts)))
            dayCounts[dayStart, default: 0] += 1
            elements.append(.init(
                entry: entry,
                sourceIndex: index,
                dayStart: dayStart,
                key: rowKeyOf(entry),
                occurrence: occurrences[index]
            ))
        }
        return RecentFilteredIndex(elements: elements, dayCounts: dayCounts)
    }

    static func maimaiIndex(
        entries: [UserMaimaiRecentScoreEntry],
        filter: RecentPlayFilter,
        calendar: Calendar = .current
    ) -> RecentFilteredIndex<UserMaimaiRecentScoreEntry> {
        makeIndex(
            entries: entries,
            matches: { filter.matches(maimai: $0) },
            timestampOf: { $0.timestamp },
            rowKeyOf: { RecentRowKey(timestamp: $0.timestamp, musicId: $0.musicId, levelIndex: $0.levelIndex) },
            calendar: calendar
        )
    }

    static func chunithmIndex(
        entries: [UserChunithmRecentScoreEntry],
        filter: RecentPlayFilter,
        calendar: Calendar = .current
    ) -> RecentFilteredIndex<UserChunithmRecentScoreEntry> {
        makeIndex(
            entries: entries,
            matches: { filter.matches(chunithm: $0) },
            timestampOf: { $0.timestamp },
            rowKeyOf: { RecentRowKey(timestamp: $0.timestamp, musicId: $0.musicId, levelIndex: $0.levelIndex) },
            calendar: calendar
        )
    }

    /// Builds rows only for `range` of the filtered index and appends them to `sections`.
    /// Rows of a day that is already the last section are appended to that section.
    static func appendRows<Entry, Row>(
        to sections: inout [RecentSessionSection<Row>],
        index: RecentFilteredIndex<Entry>,
        range: Range<Int>,
        now: Date = Date(),
        calendar: Calendar = .current,
        makeItem: (RecentFilteredIndex<Entry>.Element) -> RecentListRowItem<Row>
    ) {
        let lower = max(0, range.lowerBound)
        let upper = min(index.elements.count, range.upperBound)
        guard lower < upper else { return }

        for element in index.elements[lower..<upper] {
            let item = makeItem(element)
            if let last = sections.last, last.id == element.dayStart {
                sections[sections.count - 1].items.append(item)
            } else {
                sections.append(RecentSessionSection(
                    id: element.dayStart,
                    title: sessionDayTitle(for: element.dayStart, now: now, calendar: calendar),
                    totalCountInDay: index.dayCounts[element.dayStart] ?? 1,
                    items: [item]
                ))
            }
        }
    }

    static func rowID(for element: RecentRowKey, occurrence: Int) -> String {
        "\(element.timestamp)-\(element.musicId)-\(element.levelIndex)#\(occurrence)"
    }

    static func maimaiRow<Row>(
        element: RecentFilteredIndex<UserMaimaiRecentScoreEntry>.Element,
        duplicateTitles: Set<String>,
        calendar: Calendar = .current,
        wrap: (UserMaimaiRecentScoreEntry) -> Row
    ) -> RecentListRowItem<Row> {
        let entry = element.entry
        let option = maimaiDifficultyOption(for: entry)
        let title = entry.associatedSong?.title ?? ""
        let artist = entry.associatedSong?.basicInfo.artist ?? ""
        let coverID = entry.associatedSong?.coverId
        let isDupDX = entry.type.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() == "DX"
            && !title.isEmpty
            && duplicateTitles.contains(title)
        let judgeText = SongDetailLogic.maimaiJudgeBadgeText(from: entry.judgeStatus)
        let syncText = SongDetailLogic.maimaiSyncBadgeText(from: entry.syncStatus)

        return RecentListRowItem(
            id: rowID(for: element.key, occurrence: element.occurrence),
            entry: wrap(entry),
            title: title.isEmpty ? "曲目 #\(entry.musicId)" : title,
            artist: artist,
            coverURL: coverID.map { MaimaiDataGrabber.getSongCoverUrl(coverId: $0) },
            levelIndex: entry.levelIndex,
            difficultyBadgeText: compactDifficultyText(for: option),
            showDuplicateDXBadge: isDupDX,
            timeText: timeOnlyText(from: entry.timestamp, calendar: calendar),
            scoreText: SongDetailLogic.formatMaimaiScore(entry.achievements),
            isNewRecord: entry.newRecord,
            gradeText: entry.rateString.displayRate,
            statusBadgeText: judgeText ?? syncText,
            statusBadgeStyle: judgeText != nil ? .judge : .sync,
            judgeText: judgeText,
            syncText: syncText
        )
    }

    static func chunithmRow<Row>(
        element: RecentFilteredIndex<UserChunithmRecentScoreEntry>.Element,
        calendar: Calendar = .current,
        wrap: (UserChunithmRecentScoreEntry) -> Row
    ) -> RecentListRowItem<Row> {
        let entry = element.entry
        let option = chunithmDifficultyOption(for: entry)
        let title = entry.associatedSong?.title ?? ""
        let artist = entry.associatedSong?.artist ?? ""
        let musicID = entry.associatedSong?.musicID ?? entry.musicId
        let skipsAssociation = CFQData.Chunithm.shouldSkipAssociation(difficulty: entry.difficulty, musicId: entry.musicId)
        let hasCover = entry.associatedSong != nil || (musicID > 0 && !skipsAssociation)
        let judgeText = SongDetailLogic.chunithmJudgeBadgeText(from: entry.judgeStatus, compact: true)
        let chainText = SongDetailLogic.chunithmChainBadgeText(from: entry.chainStatus, compact: true)

        return RecentListRowItem(
            id: rowID(for: element.key, occurrence: element.occurrence),
            entry: wrap(entry),
            title: title.isEmpty ? "曲目 #\(entry.musicId)" : title,
            artist: artist,
            coverURL: hasCover ? ChunithmDataGrabber.getSongCoverUrl(musicId: String(musicID)) : nil,
            levelIndex: entry.levelIndex,
            difficultyBadgeText: compactDifficultyText(for: option),
            showDuplicateDXBadge: false,
            timeText: timeOnlyText(from: entry.timestamp, calendar: calendar),
            scoreText: SongDetailLogic.formatChunithmScore(entry.score),
            isNewRecord: entry.newRecord,
            gradeText: entry.grade.displayRate,
            statusBadgeText: judgeText ?? chainText,
            statusBadgeStyle: judgeText != nil ? .judge : .sync,
            judgeText: judgeText,
            syncText: chainText
        )
    }

    // MARK: One-shot builders (kept for callers that want everything for a given limit)

    static func buildSections(
        entries: [UserMaimaiRecentScoreEntry],
        songList: [MaimaiSongData],
        filter: RecentPlayFilter = RecentPlayFilter(),
        visibleLimit: Int = 30,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> (sections: [RecentSessionSection<UserMaimaiRecentScoreEntry>], totalFilteredCount: Int, hasMore: Bool) {
        let duplicateTitles = duplicateMaimaiTitles(in: songList)
        return buildSections(
            entries: entries,
            duplicateTitles: duplicateTitles,
            filter: filter,
            visibleLimit: visibleLimit,
            now: now,
            calendar: calendar
        )
    }

    static func buildSections(
        entries: [UserMaimaiRecentScoreEntry],
        duplicateTitles: Set<String>,
        filter: RecentPlayFilter = RecentPlayFilter(),
        visibleLimit: Int = 30,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> (sections: [RecentSessionSection<UserMaimaiRecentScoreEntry>], totalFilteredCount: Int, hasMore: Bool) {
        let index = maimaiIndex(entries: entries, filter: filter, calendar: calendar)
        var sections: [RecentSessionSection<UserMaimaiRecentScoreEntry>] = []
        let limit = max(0, visibleLimit)
        appendRows(to: &sections, index: index, range: 0..<limit, now: now, calendar: calendar) {
            maimaiRow(element: $0, duplicateTitles: duplicateTitles, calendar: calendar) { $0 }
        }
        return (sections, index.totalFilteredCount, limit < index.totalFilteredCount)
    }

    static func buildSections(
        entries: [UserChunithmRecentScoreEntry],
        filter: RecentPlayFilter = RecentPlayFilter(),
        visibleLimit: Int = 30,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> (sections: [RecentSessionSection<UserChunithmRecentScoreEntry>], totalFilteredCount: Int, hasMore: Bool) {
        let index = chunithmIndex(entries: entries, filter: filter, calendar: calendar)
        var sections: [RecentSessionSection<UserChunithmRecentScoreEntry>] = []
        let limit = max(0, visibleLimit)
        appendRows(to: &sections, index: index, range: 0..<limit, now: now, calendar: calendar) {
            chunithmRow(element: $0, calendar: calendar) { $0 }
        }
        return (sections, index.totalFilteredCount, limit < index.totalFilteredCount)
    }
}

// MARK: - Index & Row Identity Types

struct RecentRowKey: Hashable, Sendable {
    let timestamp: Int
    let musicId: Int
    let levelIndex: Int
}

struct RecentFilteredIndex<Entry> {
    struct Element {
        let entry: Entry
        let sourceIndex: Int
        let dayStart: Date
        let key: RecentRowKey
        let occurrence: Int
    }

    let elements: [Element]
    let dayCounts: [Date: Int]

    var totalFilteredCount: Int { elements.count }
}

// MARK: - Source Change Detection

/// Source arrays the recent list derives from, stored as-is so same-count edits
/// (replaced or corrected records, edited song data) are detected.
struct RecentSourceSnapshot: Equatable {
    var maiRecent: [UserMaimaiRecentScoreEntry]
    var chuRecent: [UserChunithmRecentScoreEntry]
    var maiSongs: [MaimaiSongData]

    static func == (lhs: RecentSourceSnapshot, rhs: RecentSourceSnapshot) -> Bool {
        RecentSourceChange.diff(old: lhs, new: rhs).isEmpty
    }
}

enum RecentSourceChange {
    enum Kind: Hashable, Sendable {
        case records
        case library
    }

    static func diff(old: RecentSourceSnapshot?, new: RecentSourceSnapshot) -> Set<Kind> {
        guard let old else { return [.records, .library] }
        var kinds = Set<Kind>()
        if !sourceArraysEqual(old.maiRecent, new.maiRecent, by: ==)
            || !sourceArraysEqual(old.chuRecent, new.chuRecent, by: ==) {
            kinds.insert(.records)
        }
        if !sourceArraysEqual(old.maiSongs, new.maiSongs, by: { $0.contentEquals($1) }) {
            kinds.insert(.library)
        }
        return kinds
    }
}

// MARK: - Detail Model

/// Everything `RecentDetail` shows, computed once when the detail appears (not in `init`).
struct RecentDetailModel {
    var resolvedMaiSong: MaimaiSongData?
    var resolvedChuSong: ChunithmMusicData?
    var coverURL: URL?
    var songTaskIdentity: String = "none"
    var title: String = ""
    var artist: String = ""
    var difficultyOption: SongDifficultyOption?
    var chartTypeTag: (text: String, isDX: Bool)?
    var playTimeText: String = ""
    var scoreText: String = ""
    var isNewRecord: Bool = false
    var gradeText: String = ""
    var judgeBadgeText: String?
    var syncBadgeText: String?
    var clearBadgeText: String?
    var maimaiJudgeSummary: MaimaiRecentJudgeSummary?
    var maimaiSyncSummary: MaimaiSyncCompanionSummary?
    var chunithmJudgeSummary: ChunithmRecentJudgeSummary?

    static let empty = RecentDetailModel()

    static func make(maiEntry entry: UserMaimaiRecentScoreEntry, songList: [MaimaiSongData]) -> RecentDetailModel {
        let song = RecentPlayLogic.resolveAssociatedMaimaiSong(for: entry, in: songList)
        var enriched = entry
        if enriched.associatedSong == nil {
            enriched.associatedSong = song
        }
        var model = RecentDetailModel()
        model.resolvedMaiSong = song
        model.coverURL = song.map { MaimaiDataGrabber.getSongCoverUrl(coverId: $0.coverId) }
        model.songTaskIdentity = song.map { "mai-\($0.musicId)-\($0.type)" } ?? "none"
        model.title = song?.title ?? "曲目 #\(entry.musicId)"
        model.artist = song?.basicInfo.artist ?? ""
        model.difficultyOption = RecentPlayLogic.maimaiDifficultyOption(for: enriched)
        model.chartTypeTag = RecentPlayLogic.maimaiChartTypeTag(for: entry.type)
        model.playTimeText = SongDetailLogic.relativeTimeText(from: entry.timestamp)
        model.scoreText = SongDetailLogic.formatMaimaiScore(entry.achievements)
        model.isNewRecord = entry.newRecord
        model.gradeText = entry.rateString.displayRate
        model.judgeBadgeText = SongDetailLogic.maimaiJudgeBadgeText(from: entry.judgeStatus)
        model.syncBadgeText = SongDetailLogic.maimaiSyncBadgeText(from: entry.syncStatus)
        model.maimaiJudgeSummary = MaimaiRecentJudgeSummary(entry: entry, chart: song?.charts[orNil: entry.levelIndex])
        model.maimaiSyncSummary = MaimaiSyncCompanionSummary(entry: entry)
        return model
    }

    static func make(chuEntry entry: UserChunithmRecentScoreEntry, musics: [ChunithmMusicData]) -> RecentDetailModel {
        let song = RecentPlayLogic.resolveAssociatedChunithmSong(for: entry, in: musics)
        var enriched = entry
        if enriched.associatedSong == nil {
            enriched.associatedSong = song
        }
        let musicID = song?.musicID ?? entry.musicId
        var model = RecentDetailModel()
        model.resolvedChuSong = song
        let skipsAssociation = CFQData.Chunithm.shouldSkipAssociation(difficulty: entry.difficulty, musicId: entry.musicId)
        model.coverURL = (song != nil || (musicID > 0 && !skipsAssociation)) ? ChunithmDataGrabber.getSongCoverUrl(musicId: String(musicID)) : nil
        model.songTaskIdentity = song.map { "chu-\($0.musicID)" } ?? "none"
        model.title = song?.title ?? "曲目 #\(entry.musicId)"
        model.artist = song?.artist ?? ""
        model.difficultyOption = RecentPlayLogic.chunithmDifficultyOption(for: enriched)
        model.playTimeText = SongDetailLogic.relativeTimeText(from: entry.timestamp)
        model.scoreText = SongDetailLogic.formatChunithmScore(entry.score)
        model.isNewRecord = entry.newRecord
        model.gradeText = entry.grade.displayRate
        model.judgeBadgeText = SongDetailLogic.chunithmJudgeBadgeText(from: entry.judgeStatus)
        model.syncBadgeText = SongDetailLogic.chunithmChainBadgeText(from: entry.chainStatus)
        model.clearBadgeText = SongDetailLogic.chunithmClearBadgeText(from: entry.clearStatus)
        model.chunithmJudgeSummary = ChunithmRecentJudgeSummary(entry: entry)
        return model
    }
}
