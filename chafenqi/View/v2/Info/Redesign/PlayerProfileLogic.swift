//
//  PlayerProfileLogic.swift
//  chafenqi
//
//  Pure logic behind the redesigned player profile pages (no SwiftUI views).
//

import Foundation
import CoreGraphics
import SwiftUI

enum ProfileGame {
    case maimai
    case chunithm
}

// MARK: - Formatting

enum ProfileFormat {
    /// `4820` -> `4,820`
    static func grouped(_ value: Int) -> String {
        let digits = String(value.magnitude)
        var result = ""
        for (offset, character) in digits.reversed().enumerated() {
            if offset > 0 && offset % 3 == 0 { result.append(",") }
            result.append(character)
        }
        return (value < 0 ? "-" : "") + String(result.reversed())
    }

    /// `0.2555` -> `25.5%` (one decimal, locale independent)
    static func percent(_ fraction: Double) -> String {
        String(format: "%.1f%%", fraction * 100)
    }
}

// MARK: - A1 Chunithm score buckets

enum ChunithmScoreBuckets {
    static let rankNames = ["SSS+", "SSS", "SS+", "SS", "S+", "S", "其他"]
    static let statusNames = ["AJC", "AJ", "FC", "Clear", "未通关"]

    /// Lower bounds of the first six rank buckets; everything below falls into "其他".
    private static let rankThresholds = [1_009_000, 1_007_500, 1_005_000, 1_000_000, 990_000, 975_000]

    static func rankIndex(score: Int) -> Int {
        rankThresholds.firstIndex { score >= $0 } ?? rankThresholds.count
    }

    /// `judgeStatus` from the server is `""`, `"fullcombo"` or `"alljustice"`; AJC is derived from a perfect score,
    /// and `clearStatus` distinguishes `"notclear"` (4) from cleared plays (3).
    static func statusIndex(score: Int, judgeStatus: String, clearStatus: String = "") -> Int {
        if score == 1_010_000 { return 0 }
        switch judgeStatus.trimmingCharacters(in: .whitespaces).lowercased() {
        case "alljustice": return 1
        case "fullcombo": return 2
        default:
            let clear = clearStatus.trimmingCharacters(in: .whitespaces).lowercased()
            return clear == "notclear" ? 4 : 3
        }
    }

    static func counters(for best: UserChunithmBestScores) -> (rank: [Int], status: [Int]) {
        var rank = Array(repeating: 0, count: rankNames.count)
        var status = Array(repeating: 0, count: statusNames.count)
        for entry in best {
            rank[rankIndex(score: entry.score)] += 1
            status[statusIndex(score: entry.score, judgeStatus: entry.judgeStatus, clearStatus: entry.clearStatus)] += 1
        }
        return (rank, status)
    }
}

enum MaimaiScoreBuckets {
    static let statusNames = ["AP+", "AP", "FC+", "FC", "Clear"]

    static func statusIndex(judgeStatus: String) -> Int {
        switch judgeStatus.trimmingCharacters(in: .whitespaces).lowercased() {
        case "app": return 0
        case "ap": return 1
        case "fcp": return 2
        case "fc": return 3
        default: return 4
        }
    }

    static func counters(for best: UserMaimaiBestScores) -> (rank: [Int], status: [Int]) {
        var rank = Array(repeating: 0, count: ChunithmScoreBuckets.rankNames.count)
        var status = Array(repeating: 0, count: statusNames.count)
        for entry in best {
            rank[CFQMaimaiLevelRecords.gradeIndex(achievements: entry.achievements)] += 1
            status[statusIndex(judgeStatus: entry.judgeStatus)] += 1
        }
        return (rank, status)
    }
}

// MARK: - A3 Distribution ring

enum ProfileDistributionScope {
    case played
    case all
}

enum ProfileDistributionDimension {
    case rank
    case status
}

struct ProfileDistributionSlice: Equatable, Identifiable {
    let name: String
    let count: Int
    let colorKey: String
    let fraction: Double
    var id: String { colorKey }
}

struct ProfileDistributionCenter: Equatable {
    let primary: String
    let secondary: String
}

enum ProfileDistribution {
    static let unplayedName = "未游玩"
    static let unplayedColorKey = "unplayed"

    private static let maimaiStatusNames = MaimaiScoreBuckets.statusNames

    static func names(game: ProfileGame, dimension: ProfileDistributionDimension) -> [String] {
        switch (game, dimension) {
        case (_, .rank): return ChunithmScoreBuckets.rankNames
        case (.maimai, .status): return maimaiStatusNames
        case (.chunithm, .status): return ChunithmScoreBuckets.statusNames
        }
    }

    static func slices(
        game: ProfileGame,
        dimension: ProfileDistributionDimension,
        counts: [Int],
        scope: ProfileDistributionScope,
        totalCharts: Int
    ) -> [ProfileDistributionSlice] {
        let names = names(game: game, dimension: dimension)
        let prefix = dimension == .rank ? "rank" : "status"
        var entries: [(name: String, count: Int, key: String)] = names.enumerated().map { index, name in
            (name, index < counts.count ? max(0, counts[index]) : 0, "\(prefix)-\(index)")
        }
        if scope == .all {
            let played = entries.reduce(0) { $0 + $1.count }
            entries.append((unplayedName, max(0, totalCharts - played), unplayedColorKey))
        }
        let denominator = entries.reduce(0) { $0 + $1.count }
        return entries.map {
            ProfileDistributionSlice(
                name: $0.name,
                count: $0.count,
                colorKey: $0.key,
                fraction: denominator > 0 ? Double($0.count) / Double(denominator) : 0
            )
        }
    }

    static func center(
        slices: [ProfileDistributionSlice],
        selected: String?,
        scope: ProfileDistributionScope
    ) -> ProfileDistributionCenter {
        let selectedSlice = selected.flatMap { name in slices.first { $0.name == name } }
        switch scope {
        case .played:
            let total = slices.filter { $0.colorKey != unplayedColorKey }.reduce(0) { $0 + $1.count }
            guard let slice = selectedSlice else {
                return ProfileDistributionCenter(primary: ProfileFormat.grouped(total), secondary: "已游玩谱面")
            }
            return ProfileDistributionCenter(
                primary: ProfileFormat.grouped(slice.count),
                secondary: "\(slice.name) · \(ProfileFormat.percent(slice.fraction))"
            )
        case .all:
            let total = slices.reduce(0) { $0 + $1.count }
            let count: Int
            let fraction: Double
            if let slice = selectedSlice {
                count = slice.count
                fraction = slice.fraction
            } else {
                count = slices.filter { $0.colorKey != unplayedColorKey }.reduce(0) { $0 + $1.count }
                fraction = total > 0 ? Double(count) / Double(total) : 0
            }
            return ProfileDistributionCenter(
                primary: ProfileFormat.percent(fraction),
                secondary: "\(ProfileFormat.grouped(count)) / \(ProfileFormat.grouped(total))"
            )
        }
    }

    /// Maps the cumulative value reported by `chartAngleSelection` to the slice under it.
    /// Empty slices are skipped; the very end of the ring belongs to the last non-empty slice.
    static func slice(atAngleValue value: Double, in slices: [ProfileDistributionSlice]) -> ProfileDistributionSlice? {
        guard value >= 0 else { return nil }
        let visible = slices.filter { $0.count > 0 }
        let total = Double(visible.reduce(0) { $0 + $1.count })
        guard let last = visible.last, value <= total else { return nil }
        var end = 0.0
        for slice in visible {
            end += Double(slice.count)
            if value < end { return slice }
        }
        return last
    }

    /// Tapping the selected slice again clears the selection.
    static func toggledSelection(current: String?, tapped: String) -> String? {
        current == tapped ? nil : tapped
    }

    /// A selection only stays valid while a slice of that name still exists (dimension or scope changed).
    static func validSelection(_ name: String?, in slices: [ProfileDistributionSlice]) -> String? {
        guard let name, slices.contains(where: { $0.name == name }) else { return nil }
        return name
    }

    static func isLegendInteractive(_ slice: ProfileDistributionSlice) -> Bool {
        slice.count > 0
    }

    static func toggledSelection(current: String?, tappedSlice slice: ProfileDistributionSlice) -> String? {
        guard isLegendInteractive(slice) else { return current }
        return toggledSelection(current: current, tapped: slice.name)
    }

    static func selectionAfterAngleTap(
        _ value: Double,
        current: String?,
        in slices: [ProfileDistributionSlice]
    ) -> String? {
        guard let slice = slice(atAngleValue: value, in: slices) else { return current }
        return toggledSelection(current: current, tappedSlice: slice)
    }

    static func legendAccessibilityLabel(for slice: ProfileDistributionSlice) -> String {
        "\(slice.name)，\(ProfileFormat.grouped(slice.count)) 谱，占比 \(ProfileFormat.percent(slice.fraction))"
    }

    static func stacksVertically(availableWidth: CGFloat, isAccessibilitySize: Bool) -> Bool {
        isAccessibilitySize || (availableWidth > 0 && availableWidth < 290)
    }

    /// Regular charts in the 23-level table (excludes empty levels, utage, and non-standard levels).
    static func maimaiTotalCharts(songs: [MaimaiSongData]) -> Int {
        CFQMaimaiLevelRecords.validChartKeys(from: songs).count
    }

    /// Enabled regular BASIC...ULTIMA charts; disabled charts and WORLD'S END are excluded.
    static func chunithmTotalCharts(songs: [ChunithmMusicData]) -> Int {
        CFQChunithmLevelRecords.validChartKeys(from: songs).count
    }
}

// MARK: - A4 Trophies

enum ProfileTrophyRarity: Int, CaseIterable, Comparable {
    case normal = 0
    case bronze
    case silver
    case gold
    case rainbow

    static func < (lhs: ProfileTrophyRarity, rhs: ProfileTrophyRarity) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    /// Accepts maimai (`RAINBOW`...) and chunithm (`platinum`, `copper`...) raw types, case-insensitive.
    /// Unknown values fall back to `.normal`.
    init(rawType: String) {
        switch rawType.trimmingCharacters(in: .whitespaces).lowercased() {
        case "rainbow", "platinum": self = .rainbow
        case "gold": self = .gold
        case "silver": self = .silver
        case "bronze", "copper": self = .bronze
        default: self = .normal
        }
    }

    func displayName(for game: ProfileGame) -> String {
        switch self {
        case .rainbow: return game == .maimai ? "虹" : "白金"
        case .gold: return "金"
        case .silver: return "银"
        case .bronze: return "铜"
        case .normal: return "普通"
        }
    }

    /// Chip order (excluding "all"): highest rarity first.
    static let filterOrder: [ProfileTrophyRarity] = [.rainbow, .gold, .silver, .bronze, .normal]
}

struct ProfileTrophyItem: Identifiable, Equatable {
    let id: String
    let name: String
    let description: String
    let rarity: ProfileTrophyRarity
    let isCurrent: Bool
}

enum ProfileTrophyLogic {
    static func items(maimai trophies: [UserMaimaiTrophyEntry]) -> [ProfileTrophyItem] {
        trophies.enumerated().map { index, trophy in
            ProfileTrophyItem(
                id: ProfileCollectionLogic.stableID(name: trophy.name, url: trophy.type, index: index),
                name: trophy.name,
                description: trophy.description,
                rarity: ProfileTrophyRarity(rawType: trophy.type),
                isCurrent: trophy.current
            )
        }
    }

    /// The chunithm trophy model has no `current` flag: the first trophy whose name equals `currentName` is current.
    static func items(chunithm trophies: [UserChunithmTrophyEntry], currentName: String?) -> [ProfileTrophyItem] {
        let currentIndex = currentName.flatMap { name in trophies.firstIndex { $0.name == name } }
        return trophies.enumerated().map { index, trophy in
            ProfileTrophyItem(
                id: ProfileCollectionLogic.stableID(name: trophy.name, url: trophy.type, index: index),
                name: trophy.name,
                description: trophy.description,
                rarity: ProfileTrophyRarity(rawType: trophy.type),
                isCurrent: index == currentIndex
            )
        }
    }

    /// Stable sort by rarity; equal rarities keep their original order in both directions.
    static func sorted(_ items: [ProfileTrophyItem], descending: Bool) -> [ProfileTrophyItem] {
        items.enumerated()
            .sorted { lhs, rhs in
                if lhs.element.rarity != rhs.element.rarity {
                    return descending ? lhs.element.rarity > rhs.element.rarity : lhs.element.rarity < rhs.element.rarity
                }
                return lhs.offset < rhs.offset
            }
            .map(\.element)
    }

    static func filtered(_ items: [ProfileTrophyItem], rarity: ProfileTrophyRarity?, query: String) -> [ProfileTrophyItem] {
        let byRarity = rarity.map { r in items.filter { $0.rarity == r } } ?? items
        return ProfileCollectionLogic.search(byRarity, query: query) { [$0.name, $0.description] }
    }

    static func counts(_ items: [ProfileTrophyItem]) -> (all: Int, byRarity: [ProfileTrophyRarity: Int]) {
        var byRarity: [ProfileTrophyRarity: Int] = [:]
        for item in items { byRarity[item.rarity, default: 0] += 1 }
        return (items.count, byRarity)
    }
}

// MARK: - A5 Collections

enum ProfileCollectionLogic {
    struct AreaGroup<T> {
        let area: String
        let items: [T]
    }

    /// Names and URLs repeat in the data; the index makes the id unique inside one list.
    static func stableID(name: String, url: String, index: Int) -> String {
        "\(name)|\(url)|\(index)"
    }

    static func stableID(name: String, url: String, qualifier: String, index: Int) -> String {
        qualifier.isEmpty ? stableID(name: name, url: url, index: index) : "\(name)|\(url)|\(qualifier)|\(index)"
    }

    /// Empty (or whitespace-only) queries match everything.
    static func search<T>(_ items: [T], query: String, fields: (T) -> [String]) -> [T] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return items }
        return items.filter { item in
            fields(item).contains { $0.range(of: trimmed, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
        }
    }

    /// Whether a level/rank string explicitly represents max level (`"max"`).
    static func isMaxLevel(_ raw: String) -> Bool {
        raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "max"
    }

    /// Digits of the string as a number (`"Lv.45"` -> 45, `"1,024"` -> 1024); no digits -> 0.
    static func levelValue(_ raw: String) -> Int {
        Int(raw.filter(\.isASCIIDigit)) ?? 0
    }

    static func sortedByLevel<T>(_ items: [T], descending: Bool = true, level: (T) -> Int) -> [T] {
        let keyed = items.enumerated().map { (offset: $0.offset, level: level($0.element), element: $0.element) }
        return keyed
            .sorted { lhs, rhs in
                if lhs.level != rhs.level { return descending ? lhs.level > rhs.level : lhs.level < rhs.level }
                return lhs.offset < rhs.offset
            }
            .map(\.element)
    }

    /// Unique areas in order of first appearance.
    static func areas<T>(_ items: [T], area: (T) -> String) -> [String] {
        var seen = Set<String>()
        return items.map(area).filter { seen.insert($0).inserted }
    }

    /// Groups in order of first appearance in a single pass; each group's items are sorted by level descending.
    static func groupedByArea<T>(_ items: [T], area: (T) -> String, level: (T) -> Int) -> [AreaGroup<T>] {
        var orderedAreas: [String] = []
        var areaIndices: [String: Int] = [:]
        var buckets: [[T]] = []
        for item in items {
            let key = area(item)
            if let index = areaIndices[key] {
                buckets[index].append(item)
            } else {
                areaIndices[key] = buckets.count
                orderedAreas.append(key)
                buckets.append([item])
            }
        }
        return zip(orderedAreas, buckets).map { name, bucket in
            AreaGroup(area: name, items: sortedByLevel(bucket, level: level))
        }
    }

    /// Total number of tickets held and the number of distinct kinds with a positive count.
    static func ticketSummary(_ tickets: [UserChunithmTicketEntry]) -> (total: Int, kinds: Int) {
        let held = tickets.filter { $0.count > 0 }
        return (held.reduce(0) { $0 + $1.count }, held.count)
    }
}

// MARK: - A6 Misc

enum ProfileMisc {
    /// Groups pure digit codes by four with `-`; anything else is returned unchanged.
    static func formatFriendCode(_ raw: String) -> String {
        guard !raw.isEmpty, raw.allSatisfy(\.isASCIIDigit) else { return raw }
        var groups: [String] = []
        var current = ""
        for character in raw {
            if current.count == 4 {
                groups.append(current)
                current = ""
            }
            current.append(character)
        }
        groups.append(current)
        return groups.joined(separator: "-")
    }

    /// Values above 1 are percentages (0...100) and get divided by 100; the result is clamped to 0...1.
    static func clampedExp(_ raw: Double) -> Double {
        guard !raw.isNaN else { return 0 }
        let fraction = raw > 1 ? raw / 100 : raw
        return min(max(fraction, 0), 1)
    }

    static func showsStatues(silver: Int, gold: Int, rainbow: Int) -> Bool {
        silver + gold + rainbow > 0
    }
}

enum ProfileLookup {
    struct ResolvedMaimaiCaptain: Equatable {
        let member: UserMaimaiCharacterEntry?
        let avatarURL: URL?
        let confirmedIndex: Int?
        let previewTitle: String
        let previewSubtitle: String?
    }

    static func currentNameplate(_ list: [UserMaimaiNameplateEntry]) -> UserMaimaiNameplateEntry? {
        list.first(where: \.current)
    }

    static func currentFrame(_ list: [UserMaimaiFrameEntry]) -> UserMaimaiFrameEntry? {
        list.first(where: \.current)
    }

    static func currentTrophy(_ list: [UserMaimaiTrophyEntry]) -> UserMaimaiTrophyEntry? {
        list.first(where: \.current)
    }

    /// Single source of truth for the maimai party order and captain identity.
    static func resolveMaimaiCaptain(
        characters: [UserMaimaiCharacterEntry],
        captainURL: String
    ) -> (party: [UserMaimaiCharacterEntry], captain: ResolvedMaimaiCaptain) {
        var members = characters.filter(\.current)
        let trimmedURL = captainURL.trimmingCharacters(in: .whitespacesAndNewlines)

        if !trimmedURL.isEmpty {
            if let index = members.firstIndex(where: { $0.url == trimmedURL }) {
                if index != 0 {
                    members.insert(members.remove(at: index), at: 0)
                }
                let leader = members[0]
                return (
                    members,
                    ResolvedMaimaiCaptain(
                        member: leader,
                        avatarURL: URL(string: trimmedURL),
                        confirmedIndex: 0,
                        previewTitle: leader.name,
                        previewSubtitle: previewSubtitle(for: leader)
                    )
                )
            }
            return (
                members,
                ResolvedMaimaiCaptain(
                    member: nil,
                    avatarURL: URL(string: trimmedURL),
                    confirmedIndex: nil,
                    previewTitle: "当前头像",
                    previewSubtitle: nil
                )
            )
        }

        if let first = members.first {
            return (
                members,
                ResolvedMaimaiCaptain(
                    member: first,
                    avatarURL: URL(string: first.url),
                    confirmedIndex: 0,
                    previewTitle: first.name,
                    previewSubtitle: previewSubtitle(for: first)
                )
            )
        }

        return (
            [],
            ResolvedMaimaiCaptain(
                member: nil,
                avatarURL: nil,
                confirmedIndex: nil,
                previewTitle: "当前头像",
                previewSubtitle: nil
            )
        )
    }

    /// Current party members; the one whose `url` equals `captainURL` goes first (otherwise the order is kept).
    static func party(characters: [UserMaimaiCharacterEntry], captainURL: String) -> [UserMaimaiCharacterEntry] {
        resolveMaimaiCaptain(characters: characters, captainURL: captainURL).party
    }

    static func captain(characters: [UserMaimaiCharacterEntry], captainURL: String) -> UserMaimaiCharacterEntry? {
        resolveMaimaiCaptain(characters: characters, captainURL: captainURL).captain.member
    }

    private static func previewSubtitle(for member: UserMaimaiCharacterEntry) -> String? {
        let level = ProfileHomeLogic.levelText(member.level)
        let text = [member.area, level].filter { !$0.isEmpty }.joined(separator: " · ")
        return text.isEmpty ? nil : text
    }
}

// MARK: - Batch B: profile home helpers

struct ProfileAvailability: Equatable {
    let hasInfo: Bool
    let hasStats: Bool
    let hasCollections: Bool

    var hasAny: Bool { hasInfo || hasStats || hasCollections }
}

/// Caches a one-time fallback catalog chart total so profile `body` never scans the full song catalog.
struct ProfileCatalogCountCache: Equatable {
    private(set) var cachedCount: Int?
    private(set) var cachedSongListCount: Int?

    var value: Int? { cachedCount }

    static func resolve(customCount: Int, cachedFallback: Int?) -> Int {
        if customCount > 0 { return customCount }
        return cachedFallback ?? 0
    }

    mutating func syncIfNeeded(
        customCount: Int,
        songListCount: Int,
        computeFallback: () -> Int
    ) {
        if customCount > 0 || songListCount == 0 {
            if cachedCount != nil || cachedSongListCount != nil {
                cachedCount = nil
                cachedSongListCount = nil
            }
            return
        }
        if cachedSongListCount != songListCount {
            cachedCount = computeFallback()
            cachedSongListCount = songListCount
        }
    }

    @discardableResult
    mutating func resolveIfNeeded(
        customCount: Int,
        songListCount: Int,
        computeFallback: () -> Int
    ) -> Int {
        syncIfNeeded(customCount: customCount, songListCount: songListCount, computeFallback: computeFallback)
        return Self.resolve(customCount: customCount, cachedFallback: cachedCount)
    }
}

enum ProfileHomeLogic {
    static let chunithmDefaultAvatarURL = "https://chunithm.wahlap.com/mobile/img/71e1e250b22e2f4f.png"
    static let readableContentMaxWidth: CGFloat = 720

    /// Only counts collections that have visible entries on the profile home page (excludes avatars and partners).
    static func isMaimaiExtraEmpty(_ extra: UserMaimaiExtra) -> Bool {
        extra.trophies.isEmpty && extra.characters.isEmpty
            && extra.nameplates.isEmpty && extra.frames.isEmpty
    }

    static func isChunithmExtraEmpty(_ extra: UserChunithmExtra) -> Bool {
        extra.characters.isEmpty && extra.mapIcons.isEmpty && extra.nameplates.isEmpty
            && extra.skills.isEmpty && extra.tickets.isEmpty && extra.trophies.isEmpty
    }

    static func maimaiAvailability(
        info: UserMaimaiPlayerInfoEntry?,
        best: UserMaimaiBestScores,
        custom: CFQNUser.Maimai.Custom,
        extra: UserMaimaiExtra
    ) -> ProfileAvailability {
        let hasStats = !best.isEmpty
            || custom.rankCounter.contains { $0 > 0 }
            || custom.levelRecords.levels.contains { $0.playedCount > 0 }
        return ProfileAvailability(
            hasInfo: info != nil,
            hasStats: hasStats,
            hasCollections: !isMaimaiExtraEmpty(extra)
        )
    }

    static func chunithmAvailability(
        info: UserChunithmPlayerInfo?,
        best: UserChunithmBestScores,
        custom: CFQNUser.Chunithm.Custom,
        extra: UserChunithmExtra
    ) -> ProfileAvailability {
        let hasStats = !best.isEmpty
            || custom.rankCounter.contains { $0 > 0 }
            || custom.levelRecords.levels.contains { $0.playedCount > 0 }
        return ProfileAvailability(
            hasInfo: info != nil,
            hasStats: hasStats,
            hasCollections: !isChunithmExtraEmpty(extra)
        )
    }

    static func shouldShowProfileContent(isPremium: Bool, availability: ProfileAvailability) -> Bool {
        isPremium && availability.hasAny
    }

    static func shouldShowClearAndDistribution(availability: ProfileAvailability, catalogTotal: Int) -> Bool {
        availability.hasStats || catalogTotal > 0
    }

    static func chunithmCurrentCharacterSubtitle(name: String?, rank: String?) -> String? {
        guard let trimmedName = name?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmedName.isEmpty else {
            return nil
        }
        let levelText = ProfileChunithmListLogic.characterLevelText(rank: rank ?? "")
        let combined = levelText.isEmpty ? trimmedName : "\(trimmedName) · \(levelText)"
        return currentSubtitle(combined)
    }

    /// `当前：xxx`; nil (no row subtitle) when nothing is equipped.
    static func currentSubtitle(_ name: String?) -> String? {
        guard let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return "当前：\(trimmed)"
    }

    static func captainSubtitle(name: String?, level: String?) -> String? {
        guard let name = name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else { return nil }
        let levelText = levelText(level ?? "")
        return levelText.isEmpty ? "队长：\(name)" : "队长：\(name) · \(levelText)"
    }

    /// `312` / `Lv.312` / `lv 312` -> `Lv.312`; blank stays blank.
    static func levelText(_ raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespaces)
        if text.lowercased().hasPrefix("lv") {
            text = String(text.dropFirst(2)).trimmingCharacters(in: CharacterSet(charactersIn: ". ").union(.whitespaces))
        }
        return text.isEmpty ? "" : "Lv.\(text)"
    }

    static func chunithmAvatarURL(_ raw: String) -> String {
        raw.isEmpty ? chunithmDefaultAvatarURL : raw
    }

    static func chunithmRatingText(_ rating: Double) -> String {
        String(format: "%.2f", rating)
    }

    /// Nameplate strip is cropped to fill: maimai keeps the right side of the frame, chunithm the left side of the plate.
    static func nameplateAlignment(for game: ProfileGame) -> Alignment {
        game == .maimai ? .trailing : .leading
    }

    /// "上次游玩 今天 21:30" / "昨天" / "12/03" / "2025/12/03"; "—" when the timestamp (seconds) is missing.
    static func lastPlayedSubtitle(timestamp: Int, now: Date = Date(), calendar: Calendar = .current) -> String {
        guard timestamp > 0 else { return "—" }
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp))
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let nowParts = calendar.dateComponents([.year], from: now)
        let dayDelta = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)
        ).day ?? 0
        let year = parts.year ?? 0, month = parts.month ?? 0, day = parts.day ?? 0
        if dayDelta <= 0 {
            return String(format: "上次游玩 今天 %02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
        }
        if dayDelta == 1 { return "上次游玩 昨天" }
        if year == nowParts.year { return String(format: "上次游玩 %02d/%02d", month, day) }
        return String(format: "上次游玩 %d/%02d/%02d", year, month, day)
    }

    static func maimaiHeroKPIs(
        info: UserMaimaiPlayerInfoEntry?,
        playedCount: Int,
        catalogTotal: Int,
        showStats: Bool,
        lastPlayed: Int?,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [ProfileKPI] {
        var kpis: [ProfileKPI] = []
        if let info {
            kpis.append(ProfileKPI(label: "Rating", value: ProfileFormat.grouped(info.rating), subtitle: maimaiMaxRatingSubtitle(info.maxRating)))
        }
        if showStats {
            kpis.append(ProfileKPI(label: "总游玩谱面数", value: ProfileFormat.grouped(playedCount), subtitle: catalogSubtitle(total: catalogTotal)))
        }
        if let info {
            kpis.append(ProfileKPI(
                label: "游玩次数",
                value: ProfileFormat.grouped(info.playCount),
                subtitle: lastPlayedSubtitle(timestamp: lastPlayed ?? 0, now: now, calendar: calendar)
            ))
        }
        return kpis
    }

    static func chunithmHeroKPIs(
        info: UserChunithmPlayerInfo?,
        playedCount: Int,
        catalogTotal: Int,
        showStats: Bool,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [ProfileKPI] {
        guard let info else {
            return showStats
                ? [ProfileKPI(label: "总游玩谱面数", value: ProfileFormat.grouped(playedCount), subtitle: catalogSubtitle(total: catalogTotal))]
                : []
        }
        let overpower = overpowerText(raw: info.rawOverpower, percent: info.percentOverpower)
        return [
            ProfileKPI(label: "Rating", value: chunithmRatingText(info.rating), subtitle: chunithmMaxRatingSubtitle(info.maxRating)),
            ProfileKPI(label: "OVERPOWER", value: overpower.value, subtitle: overpower.percent),
            ProfileKPI(
                label: "游玩次数",
                value: ProfileFormat.grouped(info.playCount),
                subtitle: lastPlayedSubtitle(timestamp: info.lastPlayedDate, now: now, calendar: calendar)
            ),
        ]
    }

    static func maimaiMaxRatingSubtitle(_ maxRating: Int) -> String? {
        maxRating > 0 ? "最高 \(ProfileFormat.grouped(maxRating))" : nil
    }

    static func chunithmMaxRatingSubtitle(_ maxRating: Double) -> String? {
        maxRating > 0 ? "最高 \(chunithmRatingText(maxRating))" : nil
    }

    static func overpowerText(raw: Double, percent: Double) -> (value: String, percent: String) {
        (String(format: "%.2f", raw), String(format: "%.2f%%", percent))
    }

    static func expProgressText(_ fraction: Double) -> String {
        "升级进度 \(Int((fraction * 100).rounded()))%"
    }

    static func catalogSubtitle(total: Int) -> String? {
        total > 0 ? "全曲库 \(ProfileFormat.grouped(total)) 谱" : nil
    }

    static func ticketRowTexts(_ tickets: [UserChunithmTicketEntry]) -> (subtitle: String?, trailing: String) {
        let summary = ProfileCollectionLogic.ticketSummary(tickets)
        return (summary.kinds > 0 ? "\(summary.kinds) 种" : nil, "\(summary.total) 张")
    }

    struct CurrentTrophy: Equatable {
        let name: String
        let rarity: ProfileTrophyRarity
    }

    /// The name on the player card wins; the rarity comes from the matching trophy entry (normal when unknown).
    static func maimaiCurrentTrophy(infoName: String, trophies: [UserMaimaiTrophyEntry]) -> CurrentTrophy? {
        let name = infoName.trimmingCharacters(in: .whitespaces)
        if !name.isEmpty {
            let rarity = trophies.first { $0.name == name }.map { ProfileTrophyRarity(rawType: $0.type) } ?? .normal
            return CurrentTrophy(name: name, rarity: rarity)
        }
        return ProfileLookup.currentTrophy(trophies).map {
            CurrentTrophy(name: $0.name, rarity: ProfileTrophyRarity(rawType: $0.type))
        }
    }

    static func chunithmCurrentTrophy(name: String, trophies: [UserChunithmTrophyEntry]) -> CurrentTrophy? {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        let rarity = trophies.first { $0.name == trimmed }.map { ProfileTrophyRarity(rawType: $0.type) } ?? .normal
        return CurrentTrophy(name: trimmed, rarity: rarity)
    }
}

// MARK: - A7 Clear list state

struct ProfileClearListState: Equatable {
    enum Group: Hashable {
        case grade(Int)
        case unplayed
    }

    private(set) var levelIndex: Int
    private(set) var rankFilter: Group?
    private(set) var collapsed: Set<Group>

    init(levelIndex: Int = 0) {
        self.levelIndex = levelIndex
        self.rankFilter = nil
        self.collapsed = [.unplayed]
    }

    /// Switching to another level clears the rank filter and restores the default folds.
    mutating func selectLevel(_ index: Int) {
        guard index != levelIndex else { return }
        levelIndex = index
        rankFilter = nil
        collapsed = [.unplayed]
    }

    /// Tapping the active chip again clears the filter; selecting a group ensures it starts expanded.
    mutating func toggleFilter(_ group: Group) {
        if rankFilter == group {
            rankFilter = nil
        } else {
            rankFilter = group
            collapsed.remove(group)
        }
    }

    mutating func toggleCollapse(_ group: Group) {
        if collapsed.contains(group) {
            collapsed.remove(group)
        } else {
            collapsed.insert(group)
        }
    }

    func isCollapsed(_ group: Group) -> Bool {
        collapsed.contains(group)
    }

    func visibleGroups(gradeCounts: [Int], unplayedCount: Int) -> [Group] {
        var groups: [Group] = gradeCounts.enumerated().filter { $0.element > 0 }.map { .grade($0.offset) }
        if unplayedCount > 0 { groups.append(.unplayed) }
        if let rankFilter { groups = groups.filter { $0 == rankFilter } }
        return groups
    }

    /// Highest level that has any played chart; otherwise the first level that has charts; otherwise 0.
    static func defaultLevelIndex(playedCounts: [Int], totalCounts: [Int]) -> Int {
        if let played = playedCounts.lastIndex(where: { $0 > 0 }) { return played }
        return totalCounts.firstIndex { $0 > 0 } ?? 0
    }
}

private extension Character {
    var isASCIIDigit: Bool { isASCII && isNumber }
}
