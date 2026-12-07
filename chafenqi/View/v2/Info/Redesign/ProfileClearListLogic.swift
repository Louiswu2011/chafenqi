//
//  ProfileClearListLogic.swift
//  chafenqi
//
//  Display logic for the song completion pages (maimai I6, chunithm I14). No SwiftUI.
//

import Foundation
import CoreGraphics
import SwiftUI

struct ProfileClearTypeTag: Equatable {
    let text: String
    let isDX: Bool
}

/// One song row: a played best entry or an unplayed chart.
struct ProfileClearRow: Identifiable {
    let id: String
    let game: ProfileGame
    let title: String
    let coverURL: URL
    /// maimai only (`DX` / `标准`).
    let typeTag: ProfileClearTypeTag?
    let levelIndex: Int
    /// `MAS 14.3`
    let chipText: String
    /// `nil` for unplayed charts.
    let scoreText: String?
    let ratingText: String?
    let maiSong: MaimaiSongData?
    let chuSong: ChunithmMusicData?

    fileprivate var sortKey: Double = 0
}

struct ProfileClearSegment: Equatable, Identifiable {
    let name: String
    let colorKey: String
    let fraction: Double
    var id: String { colorKey }
}

struct ProfileClearChip: Equatable, Identifiable {
    let name: String
    let colorKey: String
    let count: Int
    let group: ProfileClearListState.Group
    var id: String { colorKey }
}

enum ProfileClearListLogic {
    static let unplayedText = "未游玩"

    private static let maimaiShortNames = ["BAS", "ADV", "EXP", "MAS", "Re:M"]
    private static let chunithmShortNames = ["BAS", "ADV", "EXP", "MAS", "ULT"]

    // MARK: Texts

    /// `已玩 84 / 96 谱 · 87.5%`
    static func overviewText(played: Int, total: Int) -> String {
        let fraction = total > 0 ? Double(played) / Double(total) : 0
        return "已玩 \(ProfileFormat.grouped(played)) / \(ProfileFormat.grouped(total)) 谱 · \(ProfileFormat.percent(fraction))"
    }

    static func gradeCountText(count: Int, total: Int) -> String {
        "\(ProfileFormat.grouped(count)) / \(ProfileFormat.grouped(total))"
    }

    static func levelTitle(_ levelString: String) -> String {
        "Lv.\(levelString)"
    }

    static func maimaiScoreText(_ achievements: Double) -> String {
        SongDetailLogic.formatMaimaiScore(achievements)
    }

    static func chunithmScoreText(_ score: Int) -> String {
        ProfileFormat.grouped(score)
    }

    static func ratingText(maimai rating: Int) -> String {
        "Rating \(rating)"
    }

    static func ratingText(chunithm rating: Double) -> String {
        String(format: "Rating %.2f", rating)
    }

    static func difficultyShortName(game: ProfileGame, levelIndex: Int) -> String {
        let names = game == .maimai ? maimaiShortNames : chunithmShortNames
        return names.indices.contains(levelIndex) ? names[levelIndex] : ""
    }

    /// `MAS 14.3`; without a known constant the level string is shown instead.
    static func difficultyChipText(game: ProfileGame, levelIndex: Int, constant: Double, levelString: String) -> String {
        let name = difficultyShortName(game: game, levelIndex: levelIndex)
        let value = constant > 0 ? String(format: "%.1f", constant) : levelString
        return name.isEmpty ? value : "\(name) \(value)"
    }

    /// Mirrors `RecentPlayLogic.maimaiChartTypeTag`: `dx` -> `DX`, `sd` -> `标准`, unknown values shown upper-cased.
    static func typeTag(maimaiType: String) -> ProfileClearTypeTag? {
        RecentPlayLogic.maimaiChartTypeTag(for: maimaiType).map { ProfileClearTypeTag(text: $0.text, isDX: $0.isDX) }
    }

    static func dxTagForegroundRGB(for colorScheme: ColorScheme) -> SongRGBColor {
        colorScheme == .dark ? SongRGBColor(red255: 255, green255: 159, blue255: 10) : SongRGBColor(hex: 0xB45309)
    }

    // MARK: Overview bar and chips

    static func segmentWidths(
        fractions: [Double],
        totalWidth: CGFloat,
        spacing: CGFloat,
        minWidth: CGFloat
    ) -> [CGFloat] {
        guard !fractions.isEmpty, totalWidth.isFinite, totalWidth > 0 else {
            return Array(repeating: 0, count: fractions.count)
        }
        let activeIndices = fractions.indices.filter { fractions[$0].isFinite && fractions[$0] > 0 }
        guard !activeIndices.isEmpty else {
            return Array(repeating: 0, count: fractions.count)
        }

        let n = activeIndices.count
        let safeSpacing = max(0, spacing)
        let totalSpacing = CGFloat(max(0, n - 1)) * safeSpacing
        let available = totalWidth - totalSpacing
        guard available > 0 else {
            return Array(repeating: 0, count: fractions.count)
        }

        let effectiveMin = min(max(0, minWidth), available / CGFloat(n))
        var widths = Array(repeating: CGFloat(0), count: fractions.count)
        var unfixed = activeIndices
        var remainingWidth = available

        while !unfixed.isEmpty {
            let remainingFraction = unfixed.reduce(0.0) { $0 + fractions[$1] }
            var newlyFixed: [Int] = []

            for index in unfixed {
                let share = remainingFraction > 0
                    ? fractions[index] / remainingFraction
                    : 1.0 / Double(unfixed.count)
                let tentative = remainingWidth * CGFloat(share)
                if tentative < effectiveMin {
                    newlyFixed.append(index)
                } else {
                    widths[index] = tentative
                }
            }

            if newlyFixed.isEmpty {
                break
            }

            for index in newlyFixed {
                widths[index] = effectiveMin
                remainingWidth -= effectiveMin
            }
            let fixedSet = Set(newlyFixed)
            unfixed.removeAll { fixedSet.contains($0) }
            remainingWidth = max(0, remainingWidth)
        }

        if let maxIndex = activeIndices.max(by: { widths[$0] < widths[$1] }) {
            let excess = widths.reduce(0, +) + totalSpacing - totalWidth
            if excess > 0 {
                widths[maxIndex] = max(0, widths[maxIndex] - excess)
            }
            while widths.reduce(0, +) + totalSpacing > totalWidth && widths[maxIndex] > 0 {
                widths[maxIndex] = widths[maxIndex].nextDown
            }
        }

        return widths
    }

    /// The seven grade ratios followed by the unplayed share; sums to 1 for a non-empty level.
    static func segments(ratios: [Double], unplayedRatio: Double) -> [ProfileClearSegment] {
        var result = ChunithmScoreBuckets.rankNames.enumerated().map { index, name in
            ProfileClearSegment(name: name, colorKey: "rank-\(index)", fraction: ratios.indices.contains(index) ? ratios[index] : 0)
        }
        result.append(ProfileClearSegment(name: unplayedText, colorKey: ProfileDistribution.unplayedColorKey, fraction: unplayedRatio))
        return result
    }

    /// Non-empty groups, in display order (grades, then unplayed).
    static func chips(gradeCounts: [Int], unplayedCount: Int) -> [ProfileClearChip] {
        var result: [ProfileClearChip] = []
        for (index, count) in gradeCounts.enumerated() where count > 0 && index < ChunithmScoreBuckets.rankNames.count {
            result.append(ProfileClearChip(name: ChunithmScoreBuckets.rankNames[index], colorKey: "rank-\(index)", count: count, group: .grade(index)))
        }
        if unplayedCount > 0 {
            result.append(ProfileClearChip(name: unplayedText, colorKey: ProfileDistribution.unplayedColorKey, count: unplayedCount, group: .unplayed))
        }
        return result
    }

    // MARK: Rows

    static func maimaiRow(entry: UserMaimaiBestScoreEntry) -> ProfileClearRow? {
        guard let song = entry.associatedSong else { return nil }
        let info = SongDifficultyOption.maimaiChartInfo(for: song, levelIndex: entry.levelIndex)
        return ProfileClearRow(
            id: "mai-\(song.musicId)-\(entry.levelIndex)",
            game: .maimai,
            title: song.title,
            coverURL: song.coverURL,
            typeTag: typeTag(maimaiType: song.type),
            levelIndex: entry.levelIndex,
            chipText: difficultyChipText(game: .maimai, levelIndex: entry.levelIndex, constant: info.constant, levelString: info.level),
            scoreText: maimaiScoreText(entry.achievements),
            ratingText: ratingText(maimai: entry.rating),
            maiSong: song,
            chuSong: nil,
            sortKey: entry.achievements
        )
    }

    static func maimaiRow(chart: CFQMaimaiChartRef) -> ProfileClearRow {
        let song = chart.song
        let info = SongDifficultyOption.maimaiChartInfo(for: song, levelIndex: chart.levelIndex)
        return ProfileClearRow(
            id: "mai-\(song.musicId)-\(chart.levelIndex)",
            game: .maimai,
            title: song.title,
            coverURL: song.coverURL,
            typeTag: typeTag(maimaiType: song.type),
            levelIndex: chart.levelIndex,
            chipText: difficultyChipText(game: .maimai, levelIndex: chart.levelIndex, constant: info.constant, levelString: info.level),
            scoreText: nil,
            ratingText: nil,
            maiSong: song,
            chuSong: nil,
            sortKey: info.constant
        )
    }

    static func chunithmRow(entry: UserChunithmBestScoreEntry) -> ProfileClearRow? {
        guard let song = entry.associatedSong else { return nil }
        let info = SongDifficultyOption.chunithmChartInfo(for: song, levelIndex: entry.levelIndex)
        return ProfileClearRow(
            id: "chu-\(song.musicID)-\(entry.levelIndex)",
            game: .chunithm,
            title: song.title,
            coverURL: song.coverURL,
            typeTag: nil,
            levelIndex: entry.levelIndex,
            chipText: difficultyChipText(game: .chunithm, levelIndex: entry.levelIndex, constant: info.constant, levelString: info.level),
            scoreText: chunithmScoreText(entry.score),
            ratingText: ratingText(chunithm: entry.rating),
            maiSong: nil,
            chuSong: song,
            sortKey: Double(entry.score)
        )
    }

    static func chunithmRow(chart: CFQChunithmChartRef) -> ProfileClearRow {
        let song = chart.song
        let info = SongDifficultyOption.chunithmChartInfo(for: song, levelIndex: chart.levelIndex)
        return ProfileClearRow(
            id: "chu-\(song.musicID)-\(chart.levelIndex)",
            game: .chunithm,
            title: song.title,
            coverURL: song.coverURL,
            typeTag: nil,
            levelIndex: chart.levelIndex,
            chipText: difficultyChipText(game: .chunithm, levelIndex: chart.levelIndex, constant: info.constant, levelString: info.level),
            scoreText: nil,
            ratingText: nil,
            maiSong: nil,
            chuSong: song,
            sortKey: info.constant
        )
    }

    /// Played rows: highest score first (stable for ties).
    static func maimaiRows(entries: [UserMaimaiBestScoreEntry]) -> [ProfileClearRow] {
        sortedDescending(entries.compactMap(maimaiRow(entry:)))
    }

    /// Unplayed rows: highest constant first.
    static func maimaiRows(charts: [CFQMaimaiChartRef]) -> [ProfileClearRow] {
        sortedDescending(charts.map(maimaiRow(chart:)))
    }

    static func chunithmRows(entries: [UserChunithmBestScoreEntry]) -> [ProfileClearRow] {
        sortedDescending(entries.compactMap(chunithmRow(entry:)))
    }

    static func chunithmRows(charts: [CFQChunithmChartRef]) -> [ProfileClearRow] {
        sortedDescending(charts.map(chunithmRow(chart:)))
    }

    private static func sortedDescending(_ rows: [ProfileClearRow]) -> [ProfileClearRow] {
        rows.enumerated()
            .sorted { lhs, rhs in
                lhs.element.sortKey != rhs.element.sortKey
                    ? lhs.element.sortKey > rhs.element.sortKey
                    : lhs.offset < rhs.offset
            }
            .map(\.element)
    }
}

/// Lazily caches mapped and sorted completion rows per `(levelIndex, group)` so toggling one fold or filter never recomputes others.
final class ProfileClearRowCache {
    struct Key: Hashable {
        let levelIndex: Int
        let group: ProfileClearListState.Group
    }

    private var storage: [Key: [ProfileClearRow]] = [:]

    var count: Int { storage.count }

    func cachedRows(levelIndex: Int, group: ProfileClearListState.Group) -> [ProfileClearRow]? {
        storage[Key(levelIndex: levelIndex, group: group)]
    }

    func rows(
        levelIndex: Int,
        group: ProfileClearListState.Group,
        build: () -> [ProfileClearRow]
    ) -> [ProfileClearRow] {
        let key = Key(levelIndex: levelIndex, group: group)
        if let cached = storage[key] {
            return cached
        }
        let built = build()
        storage[key] = built
        return built
    }

    func removeAll() {
        storage.removeAll()
    }
}
