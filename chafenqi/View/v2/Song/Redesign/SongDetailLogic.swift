//
//  SongDetailLogic.swift
//  chafenqi
//

import Foundation
import SwiftUI

// MARK: - Color Primitives (UIKit-free for deterministic testing)

struct SongRGBColor: Equatable, Hashable, Sendable {
    let r: Double
    let g: Double
    let b: Double

    static let white = SongRGBColor(r: 1, g: 1, b: 1)
    static let darkInk = SongRGBColor(hex: 0x1C1C1E)

    init(r: Double, g: Double, b: Double) {
        self.r = min(max(r, 0), 1)
        self.g = min(max(g, 0), 1)
        self.b = min(max(b, 0), 1)
    }

    init(red255: Int, green255: Int, blue255: Int) {
        self.init(
            r: Double(red255) / 255.0,
            g: Double(green255) / 255.0,
            b: Double(blue255) / 255.0
        )
    }

    init(hex: UInt) {
        self.init(
            r: Double((hex >> 16) & 0xFF) / 255.0,
            g: Double((hex >> 8) & 0xFF) / 255.0,
            b: Double(hex & 0xFF) / 255.0
        )
    }

    /// WCAG contrast ratio (1...21).
    func contrastRatio(with other: SongRGBColor) -> Double {
        let a = relativeLuminance
        let b = other.relativeLuminance
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    var swiftUIColor: Color {
        Color(.sRGB, red: r, green: g, blue: b, opacity: 1)
    }

    var hsb: SongHSBColor {
        let maxVal = max(r, g, b)
        let minVal = min(r, g, b)
        let delta = maxVal - minVal

        let brightness = maxVal
        let saturation = maxVal == 0 ? 0 : delta / maxVal

        var hue = 0.0
        if delta > 0 {
            if maxVal == r {
                hue = ((g - b) / delta).truncatingRemainder(dividingBy: 6) / 6.0
            } else if maxVal == g {
                hue = ((b - r) / delta + 2.0) / 6.0
            } else {
                hue = ((r - g) / delta + 4.0) / 6.0
            }
            if hue < 0 { hue += 1.0 }
        }

        return SongHSBColor(hue: hue, saturation: saturation, brightness: brightness)
    }

    var relativeLuminance: Double {
        func linearize(_ channel: Double) -> Double {
            channel <= 0.03928 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linearize(r) + 0.7152 * linearize(g) + 0.0722 * linearize(b)
    }
}

struct SongHSBColor: Equatable, Hashable, Sendable {
    let hue: Double
    let saturation: Double
    let brightness: Double

    init(hue: Double, saturation: Double, brightness: Double) {
        let normalizedHue = hue.truncatingRemainder(dividingBy: 1.0)
        self.hue = normalizedHue < 0 ? normalizedHue + 1.0 : normalizedHue
        self.saturation = min(max(saturation, 0), 1)
        self.brightness = min(max(brightness, 0), 1)
    }

    var rgb: SongRGBColor {
        let c = brightness * saturation
        let h6 = hue * 6.0
        let x = c * (1.0 - abs(h6.truncatingRemainder(dividingBy: 2.0) - 1.0))
        let m = brightness - c

        let sector = Int(floor(h6)) % 6
        let (r1, g1, b1): (Double, Double, Double)
        switch sector {
        case 0: (r1, g1, b1) = (c, x, 0)
        case 1: (r1, g1, b1) = (x, c, 0)
        case 2: (r1, g1, b1) = (0, c, x)
        case 3: (r1, g1, b1) = (0, x, c)
        case 4: (r1, g1, b1) = (x, 0, c)
        default: (r1, g1, b1) = (c, 0, x)
        }
        return SongRGBColor(r: r1 + m, g: g1 + m, b: b1 + m)
    }
}

// MARK: - Game Theme

enum SongGameTheme: Equatable, Hashable, Sendable {
    case maimai
    case chunithm

    init(isMaimai: Bool) {
        self = isMaimai ? .maimai : .chunithm
    }

    func primaryHex(for colorScheme: ColorScheme) -> UInt {
        switch (self, colorScheme) {
        case (.maimai, .light): return 0x2F7CF6
        case (.maimai, .dark): return 0x4DA3FF
        case (.chunithm, .light): return 0xC98600
        case (.chunithm, .dark): return 0xF5B82E
        @unknown default: return 0x2F7CF6
        }
    }

    func primaryRGB(for colorScheme: ColorScheme) -> SongRGBColor {
        SongRGBColor(hex: primaryHex(for: colorScheme))
    }

    func primaryColor(for colorScheme: ColorScheme) -> Color {
        primaryRGB(for: colorScheme).swiftUIColor
    }

    func accessibleTextHex(for colorScheme: ColorScheme) -> UInt {
        switch (self, colorScheme) {
        case (.maimai, .light): return 0x175CD3
        case (.maimai, .dark): return 0x4DA3FF
        case (.chunithm, .light): return 0x8A5600
        case (.chunithm, .dark): return 0xF5B82E
        @unknown default: return 0x175CD3
        }
    }

    func accessibleTextRGB(for colorScheme: ColorScheme) -> SongRGBColor {
        SongRGBColor(hex: accessibleTextHex(for: colorScheme))
    }

    func accessibleTextColor(for colorScheme: ColorScheme) -> Color {
        accessibleTextRGB(for: colorScheme).swiftUIColor
    }

    func softTintColor(for colorScheme: ColorScheme) -> Color {
        primaryColor(for: colorScheme).opacity(colorScheme == .dark ? 0.22 : 0.14)
    }

    func primaryButtonForegroundColor(for colorScheme: ColorScheme) -> Color {
        let bg = primaryRGB(for: colorScheme)
        if bg.relativeLuminance > 0.48 {
            return SongRGBColor.darkInk.swiftUIColor
        }
        return .white
    }

    func difficultyBaseRGB(for levelIndex: Int) -> SongRGBColor {
        switch self {
        case .maimai:
            switch levelIndex {
            case 0: return SongRGBColor(red255: 128, green255: 216, blue255: 98)
            case 1: return SongRGBColor(red255: 242, green255: 218, blue255: 71)
            case 2: return SongRGBColor(red255: 237, green255: 127, blue255: 132)
            case 3: return SongRGBColor(red255: 176, green255: 122, blue255: 238)
            case 4: return SongRGBColor(red255: 206, green255: 164, blue255: 251)
            default: return SongRGBColor(red255: 176, green255: 122, blue255: 238)
            }
        case .chunithm:
            switch levelIndex {
            case 0: return SongRGBColor(red255: 73, green255: 166, blue255: 137)
            case 1: return SongRGBColor(red255: 237, green255: 123, blue255: 33)
            case 2: return SongRGBColor(red255: 205, green255: 85, blue255: 77)
            case 3: return SongRGBColor(red255: 171, green255: 104, blue255: 249)
            case 4: return SongRGBColor(red255: 129, green255: 133, blue255: 137)
            case 5: return SongRGBColor(red255: 118, green255: 124, blue255: 134)
            default: return SongRGBColor(red255: 171, green255: 104, blue255: 249)
            }
        }
    }

    func difficultyColor(for levelIndex: Int) -> Color {
        difficultyBaseRGB(for: levelIndex).swiftUIColor
    }

    func difficultyTextRGB(for levelIndex: Int, colorScheme: ColorScheme) -> SongRGBColor {
        let hsb = difficultyBaseRGB(for: levelIndex).hsb
        switch colorScheme {
        case .light:
            let darkenedBrightness = min(max(hsb.brightness * 0.54, 0.28), 0.48)
            let boostedSaturation = hsb.saturation < 0.08 ? hsb.saturation : min(1.0, max(hsb.saturation, 0.65))
            return SongHSBColor(hue: hsb.hue, saturation: boostedSaturation, brightness: darkenedBrightness).rgb
        case .dark:
            let lightenedBrightness = max(min(hsb.brightness * 1.15, 0.96), 0.86)
            let softenedSaturation = hsb.saturation * 0.72
            return SongHSBColor(hue: hsb.hue, saturation: softenedSaturation, brightness: lightenedBrightness).rgb
        @unknown default:
            return difficultyBaseRGB(for: levelIndex)
        }
    }

    func difficultyTextColor(for levelIndex: Int, colorScheme: ColorScheme) -> Color {
        difficultyTextRGB(for: levelIndex, colorScheme: colorScheme).swiftUIColor
    }

    func difficultySolidForegroundRGB(for levelIndex: Int) -> SongRGBColor {
        if self == .maimai && levelIndex == 1 {
            return .darkInk
        }
        return .white
    }

    func difficultySolidForegroundColor(for levelIndex: Int) -> Color {
        difficultySolidForegroundRGB(for: levelIndex).swiftUIColor
    }
}

// MARK: - Difficulty Options

struct SongDifficultyOption: Identifiable, Equatable, Hashable, Sendable {
    var id: Int { levelIndex }

    let levelIndex: Int
    let shortName: String
    let fullName: String
    let levelString: String
    let constant: Double
    let charter: String

    var displayValue: String {
        if constant > 0 {
            return String(format: "%.1f", constant)
        }
        return levelString.isEmpty ? "-" : levelString
    }

    private static let maimaiShortNames = ["BAS", "ADV", "EXP", "MAS", "Re:M"]
    private static let maimaiFullNames = ["Basic", "Advanced", "Expert", "Master", "Re:Master"]
    private static let chunithmShortNames = ["BAS", "ADV", "EXP", "MAS", "ULT", "WE"]
    private static let chunithmFullNames = ["Basic", "Advanced", "Expert", "Master", "Ultima", "World's End"]

    static func maimaiOptions(for song: MaimaiSongData) -> [SongDifficultyOption] {
        var options: [SongDifficultyOption] = []
        let upper = min(song.level.count, maimaiShortNames.count)
        for index in 0..<upper {
            let level = song.level[index].trimmingCharacters(in: .whitespacesAndNewlines)
            guard !level.isEmpty && level != "0" else { continue }
            let constant = song.constants[orNil: index] ?? 0.0
            let charter = song.charts[orNil: index]?.charter ?? ""
            options.append(SongDifficultyOption(
                levelIndex: index,
                shortName: maimaiShortNames[index],
                fullName: maimaiFullNames[index],
                levelString: level,
                constant: constant,
                charter: charter
            ))
        }
        return options
    }

    static func chunithmOptions(for song: ChunithmMusicData) -> [SongDifficultyOption] {
        var options: [SongDifficultyOption] = []
        for index in 0...5 {
            let info = chunithmChartInfo(for: song, levelIndex: index)
            guard info.enabled else { continue }
            options.append(SongDifficultyOption(
                levelIndex: index,
                shortName: chunithmShortNames[index],
                fullName: chunithmFullNames[index],
                levelString: info.level,
                constant: info.constant,
                charter: info.charter
            ))
        }
        return options
    }

    static func chunithmChartInfo(
        for song: ChunithmMusicData,
        levelIndex: Int
    ) -> (constant: Double, level: String, charter: String, enabled: Bool) {
        switch levelIndex {
        case 0...4:
            let chart = song.charts.getChartFromIndex(levelIndex)
            return (chart.constant, chart.level, chart.charter ?? "", chart.enabled)
        case 5:
            let we = song.charts.worldsend
            let level = song.charts.levels[orNil: 5] ?? ""
            return (we.constant, level, we.charter ?? "", we.enabled)
        default:
            return (0.0, "", "", false)
        }
    }

    static func maimaiChartInfo(
        for song: MaimaiSongData,
        levelIndex: Int
    ) -> (constant: Double, level: String, charter: String, notes: [Int]) {
        let constant = song.constants[orNil: levelIndex] ?? 0.0
        let level = song.level[orNil: levelIndex] ?? ""
        let chart = song.charts[orNil: levelIndex]
        return (constant, level, chart?.charter ?? "", chart?.notes ?? [])
    }
}

// MARK: - Maimai DX Score Summary

struct MaimaiDXScoreSummary: Equatable, Sendable {
    let score: Int
    let maxScore: Int
    let ratio: Double
    let stars: Int

    init?(dxScore: Int, notes: [Int]) {
        let totalNotes = notes.reduce(0, +)
        guard !notes.isEmpty, totalNotes > 0 else { return nil }
        let maxScore = totalNotes * 3
        let ratio = max(0.0, Double(dxScore) / Double(maxScore))
        self.score = dxScore
        self.maxScore = maxScore
        self.ratio = ratio
        switch ratio {
        case 0.97...: self.stars = 5
        case 0.95..<0.97: self.stars = 4
        case 0.93..<0.95: self.stars = 3
        case 0.90..<0.93: self.stars = 2
        case 0.85..<0.90: self.stars = 1
        default: self.stars = 0
        }
    }
}

// MARK: - Stats & Leaderboard Summary

struct SongRankSlice: Identifiable, Equatable, Sendable {
    var id: String { rank }
    let rank: String
    let count: Int
    let ratio: Double
    let colorIndex: Int
}

struct SongStatsSummary: Equatable, Sendable {
    static let rankLabels = ["SSS+", "SSS", "SS+", "SS", "S+", "S", "其他"]

    let totalPlayed: Int
    let averageScore: Double?
    let highestScore: Double
    let highestPlayerDisplay: String
    let rankSlices: [SongRankSlice]

    var nonZeroRankSlices: [SongRankSlice] {
        rankSlices.filter { $0.count > 0 }
    }

    init(stat: CFQMusicStat) {
        let safePlayed = max(0, stat.totalPlayed)
        self.totalPlayed = safePlayed
        self.averageScore = safePlayed > 0 ? stat.totalScore / Double(safePlayed) : nil
        self.highestScore = stat.highestScore
        self.highestPlayerDisplay = stat.highestPlayerNickname.isEmpty
            ? stat.highestPlayer
            : stat.highestPlayerNickname

        let rawCounts = [
            max(0, stat.ssspSplit),
            max(0, stat.sssSplit),
            max(0, stat.sspSplit),
            max(0, stat.ssSplit),
            max(0, stat.spSplit),
            max(0, stat.sSplit),
            max(0, stat.otherSplit)
        ]
        let splitSum = rawCounts.reduce(0, +)
        let denominator = max(safePlayed, splitSum)

        self.rankSlices = Self.rankLabels.enumerated().map { index, label in
            let count = rawCounts[index]
            let ratio = denominator > 0 ? Double(count) / Double(denominator) : 0.0
            return SongRankSlice(rank: label, count: count, ratio: ratio, colorIndex: index)
        }
    }

    /// Competition ranking (1,1,3): equal scores share a rank, the next rank skips.
    /// `scores` must already be in leaderboard order.
    static func competitionRanks(scores: [Double]) -> [Int] {
        var ranks: [Int] = []
        ranks.reserveCapacity(scores.count)
        for (index, score) in scores.enumerated() {
            if index > 0, score == scores[index - 1] {
                ranks.append(ranks[index - 1])
            } else {
                ranks.append(index + 1)
            }
        }
        return ranks
    }

    /// Returns the array index (for scrolling) and the displayed competition rank.
    static func findUserRank(usernames: [String], scores: [Double], currentUsername: String) -> (index: Int, rank: Int)? {
        guard !currentUsername.isEmpty else { return nil }
        guard let index = usernames.firstIndex(of: currentUsername) else { return nil }
        let ranks = competitionRanks(scores: scores)
        guard ranks.indices.contains(index) else { return (index, index + 1) }
        return (index, ranks[index])
    }
}

// MARK: - Personal Play History Summary

struct SongScoreTrendPoint: Identifiable, Equatable, Sendable {
    let id: Int
    let timestamp: Int
    let date: Date
    let score: Double
    let grade: String
}

struct SongHistorySummary<Record> {
    let playCount: Int
    let bestScore: Double?
    let recent5Average: Double?
    let trendPoints: [SongScoreTrendPoint]
    let recentPreview: [Record]
    let allRecordsDescending: [Record]

    init(
        records: [Record],
        timestamp: (Record) -> Int,
        score: (Record) -> Double,
        grade: (Record) -> String,
        knownBest: Double? = nil
    ) {
        self.playCount = records.count
        let descending = records.sorted { timestamp($0) > timestamp($1) }
        let ascending = records.sorted { timestamp($0) < timestamp($1) }

        self.allRecordsDescending = descending
        self.recentPreview = Array(descending.prefix(3))
        self.bestScore = [records.map(score).max(), knownBest].compactMap { $0 }.max()

        let recent5 = Array(descending.prefix(5))
        if recent5.isEmpty {
            self.recent5Average = nil
        } else {
            let sum = recent5.reduce(0.0) { $0 + score($1) }
            self.recent5Average = sum / Double(recent5.count)
        }

        self.trendPoints = ascending.enumerated().map { index, item in
            let ts = timestamp(item)
            return SongScoreTrendPoint(
                id: index,
                timestamp: ts,
                date: Date(timeIntervalSince1970: TimeInterval(ts)),
                score: score(item),
                grade: grade(item)
            )
        }
    }
}

extension SongHistorySummary where Record == UserMaimaiRecentScoreEntry {
    static func maimai(_ records: [UserMaimaiRecentScoreEntry], knownBest: Double? = nil) -> SongHistorySummary<UserMaimaiRecentScoreEntry> {
        SongHistorySummary(
            records: records,
            timestamp: { $0.timestamp },
            score: { $0.achievements },
            grade: { $0.rateString },
            knownBest: knownBest
        )
    }
}

extension SongHistorySummary where Record == UserChunithmRecentScoreEntry {
    static func chunithm(_ records: [UserChunithmRecentScoreEntry], knownBest: Double? = nil) -> SongHistorySummary<UserChunithmRecentScoreEntry> {
        SongHistorySummary(
            records: records,
            timestamp: { $0.timestamp },
            score: { Double($0.score) },
            grade: { $0.grade },
            knownBest: knownBest
        )
    }
}

// MARK: - Cover Color Palette (HSB Clamped)

struct CoverColorPalette: Equatable, Sendable {
    let lightAmbient: SongRGBColor
    let darkAmbient: SongRGBColor
    let lightShadow: SongRGBColor
    let darkShadow: SongRGBColor

    init(source: SongRGBColor) {
        let hsb = source.hsb
        let lightSat = min(hsb.saturation, 0.78)
        let darkSat = min(hsb.saturation, 0.82)

        let lightBright = min(max(hsb.brightness, 0.38), 0.62)
        let darkBright = min(max(hsb.brightness, 0.55), 0.78)

        let lightColor = SongHSBColor(hue: hsb.hue, saturation: lightSat, brightness: lightBright).rgb
        let darkColor = SongHSBColor(hue: hsb.hue, saturation: darkSat, brightness: darkBright).rgb

        self.lightAmbient = lightColor
        self.lightShadow = lightColor
        self.darkAmbient = darkColor
        self.darkShadow = darkColor
    }

    func ambientColor(for colorScheme: ColorScheme) -> Color {
        (colorScheme == .dark ? darkAmbient : lightAmbient).swiftUIColor
    }

    func shadowColor(for colorScheme: ColorScheme) -> Color {
        (colorScheme == .dark ? darkShadow : lightShadow).swiftUIColor
    }
}

// MARK: - Safe Tolerance Summary

struct MaimaiChartToleranceRow: Identifiable, Equatable, Sendable {
    var id: String { noteType }
    let noteType: String
    let greatText: String
    let goodText: String
    let missText: String
}

struct MaimaiChartToleranceSummary: Equatable, Sendable {
    let normalRows: [MaimaiChartToleranceRow]
    let breakGreatRangeText: String
    let breakGoodText: String
    let breakMissText: String
    let break50LossText: String
    let break100LossText: String
    let lossUntilSSS: Double
    let lossUntilSSSPlus: Double
    let breakToGreatRatio: Double?

    init?(chart: MaimaiSongData.MaimaiSongChartData, isDX: Bool) {
        guard chart.notes.count >= 5 else { return nil }
        let tap = chart.notes[0]
        let hold = chart.notes[1]
        let slide = chart.notes[2]
        let touch = chart.notes[3]
        let brk = chart.notes[4]

        let rawWeight = tap + 2 * hold + 3 * slide + touch + 5 * brk
        guard rawWeight > 0 else { return nil }

        let nor = 100.0 / Double(rawWeight)
        let fmt: (Double) -> String = { String(format: "-%.4f%%", $0) }

        var rows: [MaimaiChartToleranceRow] = [
            MaimaiChartToleranceRow(noteType: "Tap", greatText: fmt(nor * 0.2), goodText: fmt(nor * 0.5), missText: fmt(nor)),
            MaimaiChartToleranceRow(noteType: "Hold", greatText: fmt(nor * 0.4), goodText: fmt(nor), missText: fmt(nor * 2.0)),
            MaimaiChartToleranceRow(noteType: "Slide", greatText: fmt(nor * 0.6), goodText: fmt(nor * 1.5), missText: fmt(nor * 3.0))
        ]
        if isDX || touch > 0 {
            rows.append(MaimaiChartToleranceRow(noteType: "Touch", greatText: fmt(nor * 0.2), goodText: fmt(nor * 0.5), missText: fmt(nor)))
        }
        self.normalRows = rows

        if brk > 0 {
            let br = 1.0 / Double(brk)
            let greatHigh = br * 0.6 + nor
            let greatLow = br * 0.6 + nor * 2.5
            self.breakGreatRangeText = "\(fmt(greatHigh)) ~ \(fmt(greatLow))"
            self.breakGoodText = fmt(br * 0.7 + nor * 3.0)
            self.breakMissText = fmt(br + nor * 5.0)
            self.break50LossText = fmt(br * 0.25)
            self.break100LossText = fmt(br * 0.5)
            self.breakToGreatRatio = (br * 0.25) / (nor * 0.2)
        } else {
            self.breakGreatRangeText = "-"
            self.breakGoodText = "-"
            self.breakMissText = "-"
            self.break50LossText = "-"
            self.break100LossText = "-"
            self.breakToGreatRatio = nil
        }

        self.lossUntilSSS = 1.0 / (nor * 0.2)
        self.lossUntilSSSPlus = 0.5 / (nor * 0.2)
    }
}

struct ChunithmChartToleranceSummary: Equatable, Sendable {
    let totalCombo: Int
    let justiceLoss: Double
    let attackLoss: Double
    let missLoss: Double
    let sssToleranceAttacks: Double
    let sssPlusToleranceAttacks: Double

    init?(entry: UserChunithmRecentScoreEntry) {
        let total = entry.judgeCritical + entry.judgeJustice + entry.judgeAttack + entry.judgeMiss
        guard total > 0 else { return nil }
        let unit = 10000.0 / Double(total)
        let jLoss = unit
        let aLoss = 51.0 * unit
        let mLoss = 101.0 * unit
        guard aLoss > 0 else { return nil }

        self.totalCombo = total
        self.justiceLoss = jLoss
        self.attackLoss = aLoss
        self.missLoss = mLoss
        self.sssToleranceAttacks = 2500.0 / aLoss
        self.sssPlusToleranceAttacks = 1000.0 / aLoss
    }
}

// MARK: - Stats Load State

/// Load state of one stats sub-page (stats / leaderboard) so failures are not shown as empty data.
enum SongStatsLoadState: Equatable, Sendable {
    case loading
    case loaded
    case failed

    var isLoading: Bool { self == .loading }

    /// Maps a thrown error to a state. Returns `nil` for cancellation (state must stay unchanged).
    static func from(error: Error) -> SongStatsLoadState? {
        if error is CancellationError { return nil }
        if let urlError = error as? URLError, urlError.code == .cancelled { return nil }
        return .failed
    }
}

/// Medal colours for leaderboard ranks 1-3, each with a foreground meeting WCAG AA (4.5:1).
struct SongRankMedalStyle: Equatable, Sendable {
    let background: SongRGBColor
    let foreground: SongRGBColor

    static func style(for rank: Int) -> SongRankMedalStyle? {
        switch rank {
        case 1: return SongRankMedalStyle(background: SongRGBColor(hex: 0xAF9500), foreground: .darkInk)
        case 2: return SongRankMedalStyle(background: SongRGBColor(hex: 0x6E6E73), foreground: .white)
        case 3: return SongRankMedalStyle(background: SongRGBColor(hex: 0xA05A2C), foreground: .white)
        default: return nil
        }
    }
}

/// Rank-distribution chart colours: one hue (the game's primary), ordered deep to light for SSS+ ... S.
enum SongRankDistributionPalette {
    /// Per step: (black mix, white mix) applied to the primary colour.
    private static let mixes: [(black: Double, white: Double)] = [
        (0.45, 0), (0.22, 0), (0, 0), (0, 0.26), (0, 0.46), (0, 0.64)
    ]

    static func rgb(index: Int, theme: SongGameTheme, colorScheme: ColorScheme) -> SongRGBColor {
        let base = theme.primaryRGB(for: colorScheme)
        let mix = mixes[min(max(index, 0), mixes.count - 1)]
        func blend(_ c: Double) -> Double {
            (c * (1 - mix.black)) + (1 - c) * mix.white
        }
        return SongRGBColor(r: blend(base.r), g: blend(base.g), b: blend(base.b))
    }
}

/// How a stats/leaderboard sub-page should render for the current difficulty.
enum SongStatsLoadPresentation: Equatable, Sendable {
    case fullPageLoading
    /// Previous difficulty's content stays visible (dimmed) while the new one loads.
    case refreshing
    case content
    case failed

    static func resolve(hasCache: Bool, hasPreviousContent: Bool, state: SongStatsLoadState) -> SongStatsLoadPresentation {
        if hasCache { return .content }
        switch state {
        case .failed: return .failed
        case .loaded: return .content
        case .loading: return hasPreviousContent ? .refreshing : .fullPageLoading
        }
    }
}

// MARK: - General Logic Helpers

enum SongDetailLogic {
    /// Height of the stats panel below the persistent hero header; never below `minimum`.
    static func statsPanelHeight(containerHeight: CGFloat, headerHeight: CGFloat, minimum: CGFloat = 320) -> CGFloat {
        guard containerHeight.isFinite, headerHeight.isFinite else { return minimum }
        return max(minimum, containerHeight - max(0, headerHeight))
    }

    /// Left-edge swipe back from the stats panel to the overview (valid on every tab).
    static func shouldReturnFromStats(startX: CGFloat, translation: CGSize) -> Bool {
        startX <= 28 && translation.width > 58 && abs(translation.height) < 64
    }

    static func defaultSelectedDifficulty(
        options: [SongDifficultyOption],
        playedLevelIndices: Set<Int>
    ) -> Int? {
        guard !options.isEmpty else { return nil }
        let playedOptions = options.filter { playedLevelIndices.contains($0.levelIndex) }
        if let highestPlayed = playedOptions.max(by: { $0.levelIndex < $1.levelIndex }) {
            return highestPlayed.levelIndex
        }
        if let master = options.first(where: { $0.levelIndex == 3 }) {
            return master.levelIndex
        }
        return options.max(by: { $0.levelIndex < $1.levelIndex })?.levelIndex
    }

    static func bilibiliSearchURL(title: String, difficultyLabel: String, isMaimai: Bool) -> URL? {
        let gameKeyword = isMaimai ? "maimai" : "chunithm"
        let keywordParts = [title, difficultyLabel, gameKeyword]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let keyword = keywordParts.joined(separator: " ")
        guard !keyword.isEmpty else { return nil }

        var components = URLComponents()
        components.scheme = "bilibili"
        components.host = "search"
        components.queryItems = [URLQueryItem(name: "keyword", value: keyword)]
        return components.url
    }

    static func siblingMaimaiSong(for song: MaimaiSongData, in songList: [MaimaiSongData]) -> MaimaiSongData? {
        songList.first { candidate in
            candidate.title == song.title &&
            candidate.type != song.type &&
            candidate.musicId != song.musicId
        }
    }

    static func maimaiSyncBadgeText(from raw: String) -> String? {
        let normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalized.isEmpty,
              !normalized.contains("dummy"),
              normalized != "none" else {
            return nil
        }
        switch normalized {
        case "sync": return "SYNC"
        case "fs": return "FS"
        case "fsp", "fsplus", "fs+": return "FS+"
        case "fdx", "fsd": return "FDX"
        case "fdxp", "fdxplus", "fdx+", "fsdp", "fsdplus": return "FDX+"
        default:
            return normalized.replacingOccurrences(of: "plus", with: "+").uppercased()
        }
    }

    static func maimaiJudgeBadgeText(from raw: String) -> String? {
        let normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalized.isEmpty,
              !normalized.contains("dummy"),
              normalized != "none" else {
            return nil
        }
        switch normalized {
        case "fc": return "FC"
        case "fcp", "fcplus", "fc+": return "FC+"
        case "ap": return "AP"
        case "app", "applus", "ap+": return "AP+"
        default:
            return normalized.replacingOccurrences(of: "plus", with: "+").uppercased()
        }
    }

    static func chunithmJudgeBadgeText(from raw: String, compact: Bool = false) -> String? {
        let normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalized.isEmpty,
              !normalized.contains("dummy"),
              normalized != "none" else {
            return nil
        }
        switch normalized {
        case "fullcombo", "fc":
            return compact ? "FC" : "FULL COMBO"
        case "alljustice", "aj":
            return compact ? "AJ" : "ALL JUSTICE"
        case "alljusticecritical", "ajc":
            return "AJC"
        default:
            return normalized.uppercased()
        }
    }

    static func chunithmChainBadgeText(from raw: String, compact: Bool = false) -> String? {
        let normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalized.isEmpty,
              !normalized.contains("dummy"),
              normalized != "none" else {
            return nil
        }
        switch normalized {
        case "fullchain":
            return compact ? "F.CHAIN" : "FULL CHAIN"
        case "fullchain2", "fullchain+", "fullchainplus":
            return compact ? "F.CHAIN+" : "FULL CHAIN+"
        default:
            return normalized.uppercased()
        }
    }

    static func chunithmClearBadgeText(from raw: String) -> String? {
        let normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if normalized == "clear" {
            return "CLEAR"
        }
        return nil
    }

    static func formatChunithmScore(_ score: Int) -> String {
        score.formatted(.number.grouping(.automatic).locale(Locale(identifier: "en_US")))
    }

    static func formatMaimaiScore(_ achievements: Double) -> String {
        String(format: "%.4f%%", achievements)
    }

    static func relativeTimeText(from timestamp: Int, now: Date = Date(), calendar: Calendar = .current) -> String {
        guard timestamp > 0 else { return "" }
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp))
        let timeFormatter = DateFormatter()
        timeFormatter.locale = Locale(identifier: "zh_CN")
        timeFormatter.timeZone = calendar.timeZone
        timeFormatter.dateFormat = "HH:mm"

        if calendar.isDate(date, inSameDayAs: now) {
            return "今天 \(timeFormatter.string(from: date))"
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(date, inSameDayAs: yesterday) {
            return "昨天 \(timeFormatter.string(from: date))"
        }
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "zh_CN")
        dateFormatter.timeZone = calendar.timeZone
        if calendar.component(.year, from: date) == calendar.component(.year, from: now) {
            dateFormatter.dateFormat = "MM/dd HH:mm"
        } else {
            dateFormatter.dateFormat = "yy/MM/dd"
        }
        return dateFormatter.string(from: date)
    }
}
