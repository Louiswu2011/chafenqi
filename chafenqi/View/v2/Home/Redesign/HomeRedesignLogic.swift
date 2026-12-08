//
//  HomeRedesignLogic.swift
//  chafenqi
//

import Foundation
import SwiftUI

// MARK: - Formatting Helpers

enum HomeRedesignFormatting {
    static let usLocale = Locale(identifier: "en_US")

    static func groupedInteger(_ value: Int) -> String {
        value.formatted(.number.grouping(.automatic).locale(usLocale))
    }

    static func groupedDecimal(_ value: Double, fractionDigits: Int = 2) -> String {
        value.formatted(
            .number
                .grouping(.automatic)
                .precision(.fractionLength(fractionDigits))
                .locale(usLocale)
        )
    }
}

// MARK: - 1. HomeNameplateStyle

/// Translucent color stop used for ambient washes, nameplate surfaces, borders, and hairline separators.
struct HomeColorStop: Equatable, Hashable, Sendable {
    let rgb: SongRGBColor
    let opacity: Double

    init(red255: Int, green255: Int, blue255: Int, opacity: Double = 1.0) {
        self.rgb = SongRGBColor(red255: red255, green255: green255, blue255: blue255)
        self.opacity = min(max(opacity, 0), 1)
    }

    init(rgb: SongRGBColor, opacity: Double = 1.0) {
        self.rgb = rgb
        self.opacity = min(max(opacity, 0), 1)
    }

    var swiftUIColor: Color {
        rgb.swiftUIColor.opacity(opacity)
    }

    func composited(over background: SongRGBColor) -> SongRGBColor {
        SongRGBColor(
            r: rgb.r * opacity + background.r * (1.0 - opacity),
            g: rgb.g * opacity + background.g * (1.0 - opacity),
            b: rgb.b * opacity + background.b * (1.0 - opacity)
        )
    }
}

struct HomeGradientStop: Equatable, Hashable, Sendable {
    let color: HomeColorStop
    let location: Double

    var swiftUIStop: Gradient.Stop {
        Gradient.Stop(color: color.swiftUIColor, location: location)
    }
}

/// Resolves the 8 `(game x versionTheme x colorScheme)` visual palettes matching `preview-home.html`.
struct HomeNameplateStyle: Equatable, Hashable, Sendable {
    let isMaimai: Bool
    let useVersionTheme: Bool
    let isDark: Bool
    let theme: SongGameTheme
    let ambientPrimary: HomeColorStop
    let ambientSecondary: HomeColorStop
    let surfaceStops: [HomeGradientStop]
    let border: HomeColorStop
    let pillBackground: HomeColorStop
    let pillBorder: HomeColorStop
    let separator: HomeColorStop

    var surfaceColors: [HomeColorStop] {
        surfaceStops.map(\.color)
    }

    /// Minimum WCAG contrast ratio of primary label text against all surface gradient stops over the grouped background.
    func minimumPrimaryTextContrastRatio() -> Double {
        let pageBackground = isDark ? SongRGBColor(hex: 0x000000) : SongRGBColor(hex: 0xF2F2F7)
        let primaryInk = isDark ? SongRGBColor.white : SongRGBColor(hex: 0x000000)
        return surfaceStops
            .map { $0.color.composited(over: pageBackground).contrastRatio(with: primaryInk) }
            .min() ?? 1.0
    }

    static func resolve(isMaimai: Bool, useVersionTheme: Bool, colorScheme: ColorScheme) -> HomeNameplateStyle {
        resolve(isMaimai: isMaimai, useVersionTheme: useVersionTheme, isDark: colorScheme == .dark)
    }

    static func resolve(isMaimai: Bool, useVersionTheme: Bool, isDark: Bool) -> HomeNameplateStyle {
        let theme = SongGameTheme(isMaimai: isMaimai)

        switch (isMaimai, useVersionTheme, isDark) {
        // Light + Maimai + Classic
        case (true, false, false):
            return HomeNameplateStyle(
                isMaimai: true,
                useVersionTheme: false,
                isDark: false,
                theme: theme,
                ambientPrimary: HomeColorStop(red255: 58, green255: 134, blue255: 255, opacity: 0.32),
                ambientSecondary: HomeColorStop(red255: 110, green255: 180, blue255: 255, opacity: 0.22),
                surfaceStops: [
                    HomeGradientStop(color: HomeColorStop(red255: 235, green255: 246, blue255: 255, opacity: 0.96), location: 0.0),
                    HomeGradientStop(color: HomeColorStop(red255: 255, green255: 255, blue255: 255, opacity: 0.94), location: 0.52),
                    HomeGradientStop(color: HomeColorStop(red255: 226, green255: 241, blue255: 255, opacity: 0.96), location: 1.0),
                ],
                border: HomeColorStop(red255: 47, green255: 124, blue255: 246, opacity: 0.18),
                pillBackground: HomeColorStop(red255: 255, green255: 255, blue255: 255, opacity: 0.78),
                pillBorder: HomeColorStop(red255: 47, green255: 124, blue255: 246, opacity: 0.16),
                separator: HomeColorStop(red255: 47, green255: 124, blue255: 246, opacity: 0.14)
            )

        // Light + Maimai + Version Theme
        case (true, true, false):
            return HomeNameplateStyle(
                isMaimai: true,
                useVersionTheme: true,
                isDark: false,
                theme: theme,
                ambientPrimary: HomeColorStop(red255: 114, green255: 224, blue255: 212, opacity: 0.42),
                ambientSecondary: HomeColorStop(red255: 179, green255: 243, blue255: 234, opacity: 0.34),
                surfaceStops: [
                    HomeGradientStop(color: HomeColorStop(red255: 224, green255: 251, blue255: 247, opacity: 0.96), location: 0.0),
                    HomeGradientStop(color: HomeColorStop(red255: 247, green255: 254, blue255: 253, opacity: 0.95), location: 0.54),
                    HomeGradientStop(color: HomeColorStop(red255: 214, green255: 247, blue255: 242, opacity: 0.96), location: 1.0),
                ],
                border: HomeColorStop(red255: 18, green255: 152, blue255: 140, opacity: 0.18),
                pillBackground: HomeColorStop(red255: 255, green255: 255, blue255: 255, opacity: 0.80),
                pillBorder: HomeColorStop(red255: 18, green255: 152, blue255: 140, opacity: 0.16),
                separator: HomeColorStop(red255: 18, green255: 152, blue255: 140, opacity: 0.14)
            )

        // Light + Chunithm + Classic
        case (false, false, false):
            return HomeNameplateStyle(
                isMaimai: false,
                useVersionTheme: false,
                isDark: false,
                theme: theme,
                ambientPrimary: HomeColorStop(red255: 242, green255: 178, blue255: 34, opacity: 0.30),
                ambientSecondary: HomeColorStop(red255: 255, green255: 212, blue255: 92, opacity: 0.22),
                surfaceStops: [
                    HomeGradientStop(color: HomeColorStop(red255: 255, green255: 249, blue255: 230, opacity: 0.96), location: 0.0),
                    HomeGradientStop(color: HomeColorStop(red255: 255, green255: 255, blue255: 255, opacity: 0.94), location: 0.52),
                    HomeGradientStop(color: HomeColorStop(red255: 255, green255: 242, blue255: 206, opacity: 0.96), location: 1.0),
                ],
                border: HomeColorStop(red255: 201, green255: 134, blue255: 0, opacity: 0.20),
                pillBackground: HomeColorStop(red255: 255, green255: 255, blue255: 255, opacity: 0.78),
                pillBorder: HomeColorStop(red255: 201, green255: 134, blue255: 0, opacity: 0.18),
                separator: HomeColorStop(red255: 201, green255: 134, blue255: 0, opacity: 0.15)
            )

        // Light + Chunithm + Version Theme
        case (false, true, false):
            return HomeNameplateStyle(
                isMaimai: false,
                useVersionTheme: true,
                isDark: false,
                theme: theme,
                ambientPrimary: HomeColorStop(red255: 192, green255: 224, blue255: 249, opacity: 0.44),
                ambientSecondary: HomeColorStop(red255: 245, green255: 178, blue255: 225, opacity: 0.34),
                surfaceStops: [
                    HomeGradientStop(color: HomeColorStop(red255: 232, green255: 245, blue255: 254, opacity: 0.96), location: 0.0),
                    HomeGradientStop(color: HomeColorStop(red255: 244, green255: 241, blue255: 253, opacity: 0.95), location: 0.52),
                    HomeGradientStop(color: HomeColorStop(red255: 252, green255: 232, blue255: 245, opacity: 0.96), location: 1.0),
                ],
                border: HomeColorStop(red255: 164, green255: 118, blue255: 206, opacity: 0.20),
                pillBackground: HomeColorStop(red255: 255, green255: 255, blue255: 255, opacity: 0.80),
                pillBorder: HomeColorStop(red255: 164, green255: 118, blue255: 206, opacity: 0.18),
                separator: HomeColorStop(red255: 164, green255: 118, blue255: 206, opacity: 0.15)
            )

        // Dark + Maimai + Classic
        case (true, false, true):
            return HomeNameplateStyle(
                isMaimai: true,
                useVersionTheme: false,
                isDark: true,
                theme: theme,
                ambientPrimary: HomeColorStop(red255: 58, green255: 134, blue255: 255, opacity: 0.36),
                ambientSecondary: HomeColorStop(red255: 114, green255: 92, blue255: 246, opacity: 0.20),
                surfaceStops: [
                    HomeGradientStop(color: HomeColorStop(red255: 28, green255: 42, blue255: 68, opacity: 0.96), location: 0.0),
                    HomeGradientStop(color: HomeColorStop(red255: 26, green255: 28, blue255: 34, opacity: 0.98), location: 0.56),
                    HomeGradientStop(color: HomeColorStop(red255: 22, green255: 34, blue255: 54, opacity: 0.96), location: 1.0),
                ],
                border: HomeColorStop(red255: 77, green255: 163, blue255: 255, opacity: 0.26),
                pillBackground: HomeColorStop(red255: 255, green255: 255, blue255: 255, opacity: 0.11),
                pillBorder: HomeColorStop(red255: 255, green255: 255, blue255: 255, opacity: 0.16),
                separator: HomeColorStop(red255: 255, green255: 255, blue255: 255, opacity: 0.12)
            )

        // Dark + Maimai + Version Theme
        case (true, true, true):
            return HomeNameplateStyle(
                isMaimai: true,
                useVersionTheme: true,
                isDark: true,
                theme: theme,
                ambientPrimary: HomeColorStop(red255: 56, green255: 212, blue255: 198, opacity: 0.30),
                ambientSecondary: HomeColorStop(red255: 77, green255: 163, blue255: 255, opacity: 0.18),
                surfaceStops: [
                    HomeGradientStop(color: HomeColorStop(red255: 20, green255: 48, blue255: 48, opacity: 0.96), location: 0.0),
                    HomeGradientStop(color: HomeColorStop(red255: 25, green255: 30, blue255: 32, opacity: 0.98), location: 0.56),
                    HomeGradientStop(color: HomeColorStop(red255: 19, green255: 41, blue255: 44, opacity: 0.96), location: 1.0),
                ],
                border: HomeColorStop(red255: 114, green255: 234, blue255: 222, opacity: 0.24),
                pillBackground: HomeColorStop(red255: 255, green255: 255, blue255: 255, opacity: 0.11),
                pillBorder: HomeColorStop(red255: 255, green255: 255, blue255: 255, opacity: 0.15),
                separator: HomeColorStop(red255: 255, green255: 255, blue255: 255, opacity: 0.12)
            )

        // Dark + Chunithm + Classic
        case (false, false, true):
            return HomeNameplateStyle(
                isMaimai: false,
                useVersionTheme: false,
                isDark: true,
                theme: theme,
                ambientPrimary: HomeColorStop(red255: 245, green255: 184, blue255: 46, opacity: 0.30),
                ambientSecondary: HomeColorStop(red255: 235, green255: 110, blue255: 48, opacity: 0.16),
                surfaceStops: [
                    HomeGradientStop(color: HomeColorStop(red255: 54, green255: 42, blue255: 18, opacity: 0.96), location: 0.0),
                    HomeGradientStop(color: HomeColorStop(red255: 29, green255: 27, blue255: 23, opacity: 0.98), location: 0.56),
                    HomeGradientStop(color: HomeColorStop(red255: 46, green255: 35, blue255: 16, opacity: 0.96), location: 1.0),
                ],
                border: HomeColorStop(red255: 245, green255: 184, blue255: 46, opacity: 0.26),
                pillBackground: HomeColorStop(red255: 255, green255: 255, blue255: 255, opacity: 0.11),
                pillBorder: HomeColorStop(red255: 255, green255: 255, blue255: 255, opacity: 0.16),
                separator: HomeColorStop(red255: 255, green255: 255, blue255: 255, opacity: 0.12)
            )

        // Dark + Chunithm + Version Theme
        case (false, true, true):
            return HomeNameplateStyle(
                isMaimai: false,
                useVersionTheme: true,
                isDark: true,
                theme: theme,
                ambientPrimary: HomeColorStop(red255: 132, green255: 182, blue255: 238, opacity: 0.28),
                ambientSecondary: HomeColorStop(red255: 224, green255: 134, blue255: 198, opacity: 0.24),
                surfaceStops: [
                    HomeGradientStop(color: HomeColorStop(red255: 28, green255: 39, blue255: 58, opacity: 0.96), location: 0.0),
                    HomeGradientStop(color: HomeColorStop(red255: 30, green255: 27, blue255: 38, opacity: 0.98), location: 0.54),
                    HomeGradientStop(color: HomeColorStop(red255: 52, green255: 31, blue255: 49, opacity: 0.96), location: 1.0),
                ],
                border: HomeColorStop(red255: 224, green255: 158, blue255: 212, opacity: 0.26),
                pillBackground: HomeColorStop(red255: 255, green255: 255, blue255: 255, opacity: 0.11),
                pillBorder: HomeColorStop(red255: 255, green255: 255, blue255: 255, opacity: 0.16),
                separator: HomeColorStop(red255: 255, green255: 255, blue255: 255, opacity: 0.12)
            )
        }
    }
}

// MARK: - 2. HomeNameplateMetrics

struct HomeNameplateKPI: Equatable, Hashable, Sendable, Identifiable {
    var id: String { title }
    let title: String
    let value: String
}

/// Presentation metrics derived from `CFQNUser` for the hero nameplate card.
struct HomeNameplateMetrics: Equatable, Hashable, Sendable {
    let isMaimai: Bool
    let gameLabel: String
    let nickname: String
    let updatedAtText: String
    let totalRatingText: String
    let kpis: [HomeNameplateKPI]
    let isEmpty: Bool

    @MainActor
    static func from(
        user: CFQNUser,
        isMaimai: Bool? = nil,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> HomeNameplateMetrics {
        let useMaimai = isMaimai ?? (user.currentMode == 1)
        if useMaimai {
            let lastInfo = user.maimai.info.last
            let custom = user.maimai.custom
            let hasRatingBreakdown = !custom.pastSlice.isEmpty || !custom.currentSlice.isEmpty || custom.rawRating > 0
            let rawRating: Int? = if hasRatingBreakdown {
                custom.rawRating
            } else if let infoRating = lastInfo?.rating, user.maimai.isNotEmpty || infoRating > 0 {
                infoRating
            } else {
                nil
            }
            let pastRating: Int? = hasRatingBreakdown ? custom.pastRating : nil
            let currentRating: Int? = hasRatingBreakdown ? custom.currentRating : nil
            let resolvedNick = firstNonEmpty([
                user.maimai.nickname,
                lastInfo?.nickname.transformingHalfwidthFullwidth() ?? "",
            ])
            return maimai(
                nickname: resolvedNick,
                fallbackUsername: user.username,
                rawRating: rawRating,
                pastRating: pastRating,
                currentRating: currentRating,
                playCount: lastInfo?.playCount,
                updatedTimestamp: lastInfo?.timestamp,
                isNotEmpty: user.maimai.isNotEmpty,
                now: now,
                calendar: calendar
            )
        } else {
            let lastInfo = user.chunithm.info.last
            let custom = user.chunithm.custom
            let hasBest = !user.chunithm.rating.best.isEmpty || custom.b30 > 0
            let hasNew = !user.chunithm.rating.new.isEmpty || custom.n20 > 0
            let rating: Double? = if let infoRating = lastInfo?.rating, user.chunithm.isNotEmpty || infoRating > 0 {
                infoRating
            } else {
                nil
            }
            let resolvedNick = firstNonEmpty([
                user.chunithm.nickname,
                lastInfo?.nickname.transformingHalfwidthFullwidth() ?? "",
            ])
            return chunithm(
                nickname: resolvedNick,
                fallbackUsername: user.username,
                rating: rating,
                b30: hasBest ? custom.b30 : nil,
                n20: hasNew ? custom.n20 : nil,
                rawOverpower: lastInfo?.rawOverpower,
                updatedTimestamp: lastInfo?.timestamp,
                isNotEmpty: user.chunithm.isNotEmpty,
                now: now,
                calendar: calendar
            )
        }
    }

    static func maimai(
        nickname: String,
        fallbackUsername: String = "",
        rawRating: Int?,
        pastRating: Int?,
        currentRating: Int?,
        playCount: Int?,
        updatedTimestamp: Int?,
        isNotEmpty: Bool,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> HomeNameplateMetrics {
        let resolvedNickname = resolvedDisplayName(nickname: nickname, fallbackUsername: fallbackUsername)
        let updatedAtText = formattedUpdatedAt(timestamp: updatedTimestamp, now: now, calendar: calendar)
        let isEmpty = !isNotEmpty
            && rawRating == nil
            && pastRating == nil
            && currentRating == nil
            && playCount == nil
            && (updatedTimestamp ?? 0) <= 0

        return HomeNameplateMetrics(
            isMaimai: true,
            gameLabel: "舞萌 DX",
            nickname: resolvedNickname,
            updatedAtText: updatedAtText,
            totalRatingText: rawRating.map { HomeRedesignFormatting.groupedInteger($0) } ?? "—",
            kpis: [
                HomeNameplateKPI(title: "旧曲 B35", value: pastRating.map { HomeRedesignFormatting.groupedInteger($0) } ?? "—"),
                HomeNameplateKPI(title: "新曲 B15", value: currentRating.map { HomeRedesignFormatting.groupedInteger($0) } ?? "—"),
                HomeNameplateKPI(title: "游玩次数", value: playCount.map { HomeRedesignFormatting.groupedInteger($0) } ?? "—"),
            ],
            isEmpty: isEmpty
        )
    }

    static func chunithm(
        nickname: String,
        fallbackUsername: String = "",
        rating: Double?,
        b30: Double?,
        n20: Double?,
        rawOverpower: Double?,
        updatedTimestamp: Int?,
        isNotEmpty: Bool,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> HomeNameplateMetrics {
        let resolvedNickname = resolvedDisplayName(nickname: nickname, fallbackUsername: fallbackUsername)
        let updatedAtText = formattedUpdatedAt(timestamp: updatedTimestamp, now: now, calendar: calendar)
        let isEmpty = !isNotEmpty
            && rating == nil
            && b30 == nil
            && n20 == nil
            && rawOverpower == nil
            && (updatedTimestamp ?? 0) <= 0

        return HomeNameplateMetrics(
            isMaimai: false,
            gameLabel: "中二节奏",
            nickname: resolvedNickname,
            updatedAtText: updatedAtText,
            totalRatingText: rating.map { String(format: "%.2f", $0) } ?? "—",
            kpis: [
                HomeNameplateKPI(title: "Best 30", value: b30.map { String(format: "%.2f", $0) } ?? "—"),
                HomeNameplateKPI(title: "New 20", value: n20.map { String(format: "%.2f", $0) } ?? "—"),
                HomeNameplateKPI(
                    title: "OVERPOWER",
                    value: rawOverpower.map { HomeRedesignFormatting.groupedDecimal($0, fractionDigits: 2) } ?? "—"
                ),
            ],
            isEmpty: isEmpty
        )
    }

    private static func firstNonEmpty(_ candidates: [String]) -> String {
        for candidate in candidates {
            let trimmed = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                return trimmed
            }
        }
        return ""
    }

    private static func resolvedDisplayName(nickname: String, fallbackUsername: String) -> String {
        let resolved = firstNonEmpty([nickname, fallbackUsername])
        return resolved.isEmpty ? "—" : resolved
    }

    private static func formattedUpdatedAt(timestamp: Int?, now: Date, calendar: Calendar) -> String {
        guard let timestamp, timestamp > 0 else {
            return "尚未上传成绩"
        }
        let relative = SongDetailLogic.relativeTimeText(from: timestamp, now: now, calendar: calendar)
        return relative.isEmpty ? "尚未上传成绩" : "更新于 \(relative)"
    }
}

// MARK: - 3. HomeTeamSummary

enum HomeTeamSummary: Equatable, Hashable, Sendable {
    case loading
    case notJoined
    /// Membership/details failed to load and nothing about the team is known: not "not joined".
    case unavailable
    case joined(name: String, subtitle: String)

    @MainActor
    static func resolve(team: CFQTeam) -> HomeTeamSummary {
        resolve(
            isLoading: team.isLoading, teamLoadFailed: team.teamLoadFailed, current: team.current,
            teams: team.list, entries: team.listSnapshot.thisMonth)
    }

    static func resolve(
        isLoading: Bool,
        teamLoadFailed: Bool = false,
        current: TeamInfo,
        teams: [TeamBasicInfo]
    ) -> HomeTeamSummary {
        resolve(
            isLoading: isLoading, teamLoadFailed: teamLoadFailed, current: current, teams: teams,
            entries: TeamLeaderboardLogic.entries(teams, scope: .thisMonth))
    }

    /// `entries` is the already ranked this-month board of `teams` (`TeamListSnapshot.thisMonth`).
    static func resolve(
        isLoading: Bool,
        teamLoadFailed: Bool,
        current: TeamInfo,
        teams: [TeamBasicInfo],
        entries: [TeamLeaderboardLogic.Entry]
    ) -> HomeTeamSummary {
        if isLoading {
            return .loading
        }
        let name = current.info.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            return teamLoadFailed ? .unavailable : .notJoined
        }
        let memberCount = current.members.count
        let teamId: Int? = if current.info.id > 0 {
            current.info.id
        } else {
            teams.first(where: {
                $0.displayName.trimmingCharacters(in: .whitespacesAndNewlines) == name
            })?.id
        }
        // Same ranking as the team card and the leaderboard.
        let display = teamId.map { TeamCardLogic.rankDisplay(of: $0, entries: entries) } ?? .unknown
        let subtitle = switch display {
        case .ranked(let rank): "本月排名 #\(rank) · \(memberCount) 名成员"
        case .notParticipating: "本月未参加 · \(memberCount) 名成员"
        case .unknown: "\(memberCount) 名成员"
        }
        return .joined(name: name, subtitle: subtitle)
    }
}

// MARK: - 4. HomeRecentCardLogic

enum HomeRecentPromptTone: Equatable, Hashable, Sendable {
    case gold
    case green
    case tint
}

enum HomeRecentSource: Equatable, Hashable {
    case maimai(UserMaimaiRecentScoreEntry)
    case chunithm(UserChunithmRecentScoreEntry)
}

/// Reduced-noise preview row model for H4: short difficulty only (no constant) and single grade badge.
struct HomeRecentItem: Identifiable, Equatable, Hashable {
    let id: String
    let source: HomeRecentSource
    let title: String
    let coverURL: URL?
    let levelIndex: Int
    let difficultyShortText: String
    let showDuplicateDXBadge: Bool
    let promptCode: String
    let promptText: String
    let promptTone: HomeRecentPromptTone
    let relativeTimeText: String
    let scoreText: String
    let gradeText: String
}

enum HomeRecentCardLogic {
    static func promptText(for code: String) -> String {
        recommendPrompts[code] ?? code
    }

    static func promptTone(for code: String) -> HomeRecentPromptTone {
        switch code {
        case "MAX", "NR":
            return .gold
        case "AP", "AJ", "FC":
            return .green
        default:
            return .tint
        }
    }

    static func maimaiItems(
        from recommended: [UserMaimaiRecentScoreEntry: String],
        songList: [MaimaiSongData],
        maxCount: Int = 3,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [HomeRecentItem] {
        maimaiItems(
            from: recommended,
            duplicateTitles: RecentPlayLogic.duplicateMaimaiTitles(in: songList),
            maxCount: maxCount,
            now: now,
            calendar: calendar
        )
    }

    private static func sortedRecommended<Entry>(
        _ recommended: [Entry: String],
        maxCount: Int,
        timestamp: (Entry) -> Int,
        musicId: (Entry) -> Int
    ) -> [(Entry, String)] {
        guard maxCount > 0, !recommended.isEmpty else { return [] }
        let sorted = recommended.sorted { lhs, rhs in
            let w1 = recommendWeights[lhs.value] ?? 0
            let w2 = recommendWeights[rhs.value] ?? 0
            if w1 != w2 { return w1 > w2 }
            let t1 = timestamp(lhs.key)
            let t2 = timestamp(rhs.key)
            if t1 != t2 { return t1 > t2 }
            return musicId(lhs.key) < musicId(rhs.key)
        }
        return Array(sorted.prefix(maxCount))
    }

    static func maimaiItems(
        from recommended: [UserMaimaiRecentScoreEntry: String],
        duplicateTitles: Set<String>,
        maxCount: Int = 3,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [HomeRecentItem] {
        let picked = sortedRecommended(
            recommended,
            maxCount: maxCount,
            timestamp: \.timestamp,
            musicId: \.musicId
        )

        return picked.map { entry, code in
            let option = RecentPlayLogic.maimaiDifficultyOption(for: entry)
            let rawTitle = entry.associatedSong?.title ?? ""
            let title = rawTitle.isEmpty ? "曲目 #\(entry.musicId)" : rawTitle
            let isDupDX = entry.type.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() == "DX"
                && !rawTitle.isEmpty
                && duplicateTitles.contains(rawTitle)

            return HomeRecentItem(
                id: "\(code)-\(entry.timestamp)-\(entry.musicId)-\(entry.levelIndex)",
                source: .maimai(entry),
                title: title,
                coverURL: entry.associatedSong.map { MaimaiDataGrabber.getSongCoverUrl(coverId: $0.coverId) },
                levelIndex: entry.levelIndex,
                difficultyShortText: option.shortName,
                showDuplicateDXBadge: isDupDX,
                promptCode: code,
                promptText: promptText(for: code),
                promptTone: promptTone(for: code),
                relativeTimeText: SongDetailLogic.relativeTimeText(from: entry.timestamp, now: now, calendar: calendar),
                scoreText: SongDetailLogic.formatMaimaiScore(entry.achievements),
                gradeText: entry.rateString.displayRate
            )
        }
    }

    static func chunithmItems(
        from recommended: [UserChunithmRecentScoreEntry: String],
        maxCount: Int = 3,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [HomeRecentItem] {
        let picked = sortedRecommended(
            recommended,
            maxCount: maxCount,
            timestamp: \.timestamp,
            musicId: \.musicId
        )

        return picked.map { entry, code in
            let isWE = CFQData.Chunithm.isWorldsEnd(difficulty: entry.difficulty)
            let levelIndex = isWE ? 5 : entry.levelIndex
            let difficultyShortText = isWE ? "WE" : RecentPlayLogic.chunithmDifficultyOption(for: entry).shortName
            let rawTitle = entry.associatedSong?.title ?? ""
            let title = rawTitle.isEmpty ? "曲目 #\(entry.musicId)" : rawTitle
            let skipsAssociation = CFQData.Chunithm.shouldSkipAssociation(difficulty: entry.difficulty, musicId: entry.musicId)
            let musicID = entry.associatedSong?.musicID ?? entry.musicId
            let hasCover = entry.associatedSong != nil || (musicID > 0 && !skipsAssociation)

            return HomeRecentItem(
                id: "\(code)-\(entry.timestamp)-\(entry.musicId)-\(levelIndex)",
                source: .chunithm(entry),
                title: title,
                coverURL: hasCover ? ChunithmDataGrabber.getSongCoverUrl(musicId: String(musicID)) : nil,
                levelIndex: levelIndex,
                difficultyShortText: difficultyShortText,
                showDuplicateDXBadge: false,
                promptCode: code,
                promptText: promptText(for: code),
                promptTone: promptTone(for: code),
                relativeTimeText: SongDetailLogic.relativeTimeText(from: entry.timestamp, now: now, calendar: calendar),
                scoreText: SongDetailLogic.formatChunithmScore(entry.score),
                gradeText: entry.grade.displayRate
            )
        }
    }
}

// MARK: - 5. HomeRatingSpectrumLogic

enum HomeRatingSlice: String, Equatable, Hashable, Sendable {
    case old
    case new
}

struct HomeRatingSpectrumItem: Identifiable, Equatable, Hashable {
    let id: String
    let slice: HomeRatingSlice
    let rank: Int
    let musicId: Int
    let title: String
    let coverURL: URL?
    let showDuplicateDXBadge: Bool
    let levelIndex: Int
    let difficultyShortText: String
    let constantText: String
    let scoreText: String
    let gradeText: String
    let ratingValue: Double
    let ratingText: String
    let maimaiSong: MaimaiSongData?
    let chunithmSong: ChunithmMusicData?
}

enum HomeRatingSpectrumLogic {
    static let minBarRatio: Double = 0.28
    static let maxBarRatio: Double = 0.94
    static let uniformBarRatio: Double = 0.65

    static func normalizedBarHeight(value: Double, min minValue: Double, max maxValue: Double) -> Double {
        guard value.isFinite, minValue.isFinite, maxValue.isFinite, minValue < maxValue else {
            return uniformBarRatio
        }
        let ratio = Swift.min(Swift.max((value - minValue) / (maxValue - minValue), 0), 1)
        return minBarRatio + ratio * (maxBarRatio - minBarRatio)
    }

    static func index(forRatio ratio: Double, count: Int) -> Int {
        guard count > 0, ratio.isFinite else { return 0 }
        let clamped = Swift.min(Swift.max(ratio, 0), 1)
        return Swift.min(Int(floor(clamped * Double(count))), count - 1)
    }

    static func sliceStartIndex(for slice: HomeRatingSlice, oldCount: Int, newCount: Int) -> Int? {
        switch slice {
        case .old:
            return oldCount > 0 ? 0 : nil
        case .new:
            return newCount > 0 ? max(0, oldCount) : nil
        }
    }

    static func sliceTitle(for slice: HomeRatingSlice, isMaimai: Bool) -> String {
        switch (isMaimai, slice) {
        case (true, .old): return "旧曲 B35"
        case (true, .new): return "新曲 B15"
        case (false, .old): return "Best 30"
        case (false, .new): return "New 20"
        }
    }

    static func barColor(for slice: HomeRatingSlice, isMaimai: Bool, colorScheme: ColorScheme) -> SongRGBColor {
        switch slice {
        case .old:
            return SongGameTheme(isMaimai: isMaimai).primaryRGB(for: colorScheme)
        case .new:
            switch (isMaimai, colorScheme == .dark) {
            case (true, false): return SongRGBColor(hex: 0x0FA3B1)
            case (true, true): return SongRGBColor(hex: 0x38D9C8)
            case (false, false): return SongRGBColor(hex: 0xD96432)
            case (false, true): return SongRGBColor(hex: 0xFF8A50)
            }
        }
    }

    static func floorSummary(items: [HomeRatingSpectrumItem], isMaimai: Bool) -> String {
        let oldRatings = items.filter { $0.slice == .old }.map(\.ratingValue)
        let newRatings = items.filter { $0.slice == .new }.map(\.ratingValue)
        return floorSummary(oldRatings: oldRatings, newRatings: newRatings, isMaimai: isMaimai)
    }

    static func floorSummary(oldRatings: [Double], newRatings: [Double], isMaimai: Bool) -> String {
        func formatSlice(label: String, values: [Double]) -> String? {
            guard !values.isEmpty, let floorValue = values.min() else { return nil }
            let average = values.reduce(0.0, +) / Double(values.count)
            if isMaimai {
                return "\(label)均值 \(String(format: "%.1f", average)) · 地板 \(Int(floorValue.rounded()))"
            }
            return "\(label)均值 \(String(format: "%.2f", average)) · 地板 \(String(format: "%.2f", floorValue))"
        }

        let oldLabel = isMaimai ? "旧曲" : "Best "
        let newLabel = isMaimai ? "新曲" : "New "
        return [
            formatSlice(label: oldLabel, values: oldRatings),
            formatSlice(label: newLabel, values: newRatings),
        ]
        .compactMap { $0 }
        .joined(separator: " ｜ ")
    }

    static func maimaiItems(
        pastSlice: UserMaimaiBestScores,
        currentSlice: UserMaimaiBestScores,
        songList: [MaimaiSongData]
    ) -> [HomeRatingSpectrumItem] {
        maimaiItems(
            pastSlice: pastSlice,
            currentSlice: currentSlice,
            duplicateTitles: RecentPlayLogic.duplicateMaimaiTitles(in: songList)
        )
    }

    private static func chartConstantText(constant: Double, level: String) -> String {
        if constant > 0 {
            return String(format: "%.1f", constant)
        }
        return level.isEmpty ? "-" : level
    }

    static func maimaiItems(
        pastSlice: UserMaimaiBestScores,
        currentSlice: UserMaimaiBestScores,
        duplicateTitles: Set<String> = []
    ) -> [HomeRatingSpectrumItem] {
        func build(_ entries: ArraySlice<UserMaimaiBestScoreEntry>, slice: HomeRatingSlice) -> [HomeRatingSpectrumItem] {
            entries.enumerated().map { offset, entry in
                let rank = offset + 1
                let song = entry.associatedSong
                let rawTitle = song?.title ?? ""
                let title = rawTitle.isEmpty ? "曲目 #\(entry.musicId)" : rawTitle
                let isDupDX = entry.type.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() == "DX"
                    && !rawTitle.isEmpty
                    && duplicateTitles.contains(rawTitle)
                let constantText: String = if let song {
                    {
                        let info = SongDifficultyOption.maimaiChartInfo(for: song, levelIndex: entry.levelIndex)
                        return chartConstantText(constant: info.constant, level: info.level)
                    }()
                } else {
                    "-"
                }
                let rating = entry.rating
                return HomeRatingSpectrumItem(
                    id: "\(slice.rawValue)-\(rank)-\(entry.musicId)-\(entry.levelIndex)",
                    slice: slice,
                    rank: rank,
                    musicId: entry.musicId,
                    title: title,
                    coverURL: song.map { MaimaiDataGrabber.getSongCoverUrl(coverId: $0.coverId) },
                    showDuplicateDXBadge: isDupDX,
                    levelIndex: entry.levelIndex,
                    difficultyShortText: SongListLogic.difficultyShortName(for: entry.levelIndex, isMaimai: true),
                    constantText: constantText,
                    scoreText: SongDetailLogic.formatMaimaiScore(entry.achievements),
                    gradeText: entry.rateString.displayRate,
                    ratingValue: Double(rating),
                    ratingText: "\(rating)",
                    maimaiSong: song,
                    chunithmSong: nil
                )
            }
        }

        return build(pastSlice.prefix(35), slice: .old) + build(currentSlice.prefix(15), slice: .new)
    }

    static func chunithmItems(
        best: [UserChunithmRatingListEntry],
        new: [UserChunithmRatingListEntry]
    ) -> [HomeRatingSpectrumItem] {
        func build(_ entries: ArraySlice<UserChunithmRatingListEntry>, slice: HomeRatingSlice) -> [HomeRatingSpectrumItem] {
            entries.enumerated().map { offset, entry in
                let rank = offset + 1
                let song = entry.associatedBestEntry?.associatedSong
                let rawTitle = song?.title ?? ""
                let title = rawTitle.isEmpty ? "曲目 #\(entry.musicId)" : rawTitle
                let constantText: String = if let song {
                    {
                        let info = SongDifficultyOption.chunithmChartInfo(for: song, levelIndex: entry.levelIndex)
                        return chartConstantText(constant: info.constant, level: info.level)
                    }()
                } else {
                    "-"
                }
                let difficultyShort = entry.levelIndex == 5
                    ? "WE"
                    : SongListLogic.difficultyShortName(for: entry.levelIndex, isMaimai: false)
                let rating = entry.rating
                let musicID = song?.musicID ?? entry.musicId

                return HomeRatingSpectrumItem(
                    id: "\(slice.rawValue)-\(rank)-\(entry.musicId)-\(entry.levelIndex)",
                    slice: slice,
                    rank: rank,
                    musicId: entry.musicId,
                    title: title,
                    coverURL: musicID > 0 ? ChunithmDataGrabber.getSongCoverUrl(musicId: String(musicID)) : nil,
                    showDuplicateDXBadge: false,
                    levelIndex: entry.levelIndex,
                    difficultyShortText: difficultyShort,
                    constantText: constantText,
                    scoreText: SongDetailLogic.formatChunithmScore(entry.score),
                    gradeText: entry.grade.displayRate,
                    ratingValue: rating,
                    ratingText: String(format: "%.2f", rating),
                    maimaiSong: nil,
                    chunithmSong: song
                )
            }
        }

        return build(best.prefix(30), slice: .old) + build(new.prefix(20), slice: .new)
    }
}

// MARK: - 6. HomeDeltaCardLogic

enum HomeDeltaTrend: Equatable, Hashable, Sendable {
    case up
    case down
    case flat
}

enum HomeDeltaSource {
    case maimai(CFQMaimaiDayRecords.CFQMaimaiDayRecord)
    case chunithm(CFQChunithmDayRecords.CFQChunithmDayRecord)
}

struct HomeDeltaDayItem: Identifiable, Equatable {
    let id: Date
    let dateText: String
    let shortDayText: String
    let deltaText: String
    let deltaTrend: HomeDeltaTrend
    let playCount: Int
    let playCountText: String
    let durationText: String
    let averageScoreText: String
    let estimatedCostText: String
    let source: HomeDeltaSource

    static func == (lhs: HomeDeltaDayItem, rhs: HomeDeltaDayItem) -> Bool {
        lhs.id == rhs.id
            && lhs.dateText == rhs.dateText
            && lhs.shortDayText == rhs.shortDayText
            && lhs.deltaText == rhs.deltaText
            && lhs.deltaTrend == rhs.deltaTrend
            && lhs.playCount == rhs.playCount
            && lhs.playCountText == rhs.playCountText
            && lhs.durationText == rhs.durationText
            && lhs.averageScoreText == rhs.averageScoreText
            && lhs.estimatedCostText == rhs.estimatedCostText
    }
}

enum HomeDeltaCardLogic {
    static let maxRecentDays = 7

    private static func durationSeconds(from timestamps: [Int]) -> Int {
        guard let minTs = timestamps.min(), let maxTs = timestamps.max() else { return 0 }
        return max(0, maxTs - minTs)
    }

    static func maimaiItems(
        from dayRecords: CFQMaimaiDayRecords,
        pricePerTrack: String,
        calendar: Calendar = .current
    ) -> [HomeDeltaDayItem] {
        let recent = dayRecords.records
            .sorted { $0.date < $1.date }
            .suffix(maxRecentDays)

        return recent.map { record in
            let playCount = record.recentEntries.count
            let durationSeconds = durationSeconds(from: record.recentEntries.map(\.timestamp))
            let delta = formatMaimaiDelta(hasDelta: record.hasDelta, ratingDelta: record.ratingDelta)
            let avgScoreText: String = if playCount > 0 {
                SongDetailLogic.formatMaimaiScore(
                    record.recentEntries.reduce(0.0) { $0 + $1.achievements } / Double(playCount)
                )
            } else {
                "—"
            }

            return HomeDeltaDayItem(
                id: record.date,
                dateText: formatDateMonthDay(record.date, calendar: calendar),
                shortDayText: formatShortDay(record.date, calendar: calendar),
                deltaText: delta.text,
                deltaTrend: delta.trend,
                playCount: playCount,
                playCountText: "\(playCount) 曲",
                durationText: formatDuration(seconds: durationSeconds),
                averageScoreText: avgScoreText,
                estimatedCostText: formatEstimatedCost(playCount: playCount, pricePerTrack: pricePerTrack),
                source: .maimai(record)
            )
        }
    }

    static func chunithmItems(
        from dayRecords: CFQChunithmDayRecords,
        pricePerTrack: String,
        calendar: Calendar = .current
    ) -> [HomeDeltaDayItem] {
        let recent = dayRecords.records
            .sorted { $0.date < $1.date }
            .suffix(maxRecentDays)

        return recent.map { record in
            let playCount = record.recentEntries.count
            let durationSeconds = durationSeconds(from: record.recentEntries.map(\.timestamp))
            let delta = formatChunithmDelta(hasDelta: record.hasDelta, ratingDelta: record.ratingDelta)
            let avgScoreText: String = if playCount > 0 {
                SongDetailLogic.formatChunithmScore(
                    Int((record.recentEntries.reduce(0.0) { $0 + Double($1.score) } / Double(playCount)).rounded())
                )
            } else {
                "—"
            }

            return HomeDeltaDayItem(
                id: record.date,
                dateText: formatDateMonthDay(record.date, calendar: calendar),
                shortDayText: formatShortDay(record.date, calendar: calendar),
                deltaText: delta.text,
                deltaTrend: delta.trend,
                playCount: playCount,
                playCountText: "\(playCount) 曲",
                durationText: formatDuration(seconds: durationSeconds),
                averageScoreText: avgScoreText,
                estimatedCostText: formatEstimatedCost(playCount: playCount, pricePerTrack: pricePerTrack),
                source: .chunithm(record)
            )
        }
    }

    static func defaultSelectedIndex(for items: [HomeDeltaDayItem]) -> Int {
        max(0, items.count - 1)
    }

    static func formatDateMonthDay(_ date: Date, calendar: Calendar = .current) -> String {
        let month = calendar.component(.month, from: date)
        let day = calendar.component(.day, from: date)
        return "\(month)月\(day)日"
    }

    static func formatShortDay(_ date: Date, calendar: Calendar = .current) -> String {
        let day = calendar.component(.day, from: date)
        return "\(day)日"
    }

    static func formatMaimaiDelta(hasDelta: Bool, ratingDelta: Int) -> (text: String, trend: HomeDeltaTrend) {
        guard hasDelta, ratingDelta != 0 else { return ("持平", .flat) }
        return ratingDelta > 0 ? ("+\(ratingDelta)", .up) : ("\(ratingDelta)", .down)
    }

    static func formatChunithmDelta(hasDelta: Bool, ratingDelta: Double) -> (text: String, trend: HomeDeltaTrend) {
        guard hasDelta, ratingDelta.isFinite else { return ("持平", .flat) }
        let hundredths = Int((abs(ratingDelta) * 100.0).rounded())
        guard hundredths > 0 else { return ("持平", .flat) }
        let magnitude = String(format: "%.2f", Double(hundredths) / 100.0)
        return ratingDelta > 0 ? ("+\(magnitude)", .up) : ("-\(magnitude)", .down)
    }

    static func formatDuration(seconds: Int) -> String {
        let clamped = max(0, seconds)
        if clamped < 60 {
            return "<1m"
        }
        let totalMinutes = clamped / 60
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours > 0 {
            return String(format: "%dh %02dm", hours, minutes)
        }
        return "\(minutes)m"
    }

    static func resolvedUnitPrice(from raw: String) -> Double {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let parsed = Double(trimmed),
              parsed.isFinite,
              parsed >= 0,
              parsed <= 10_000 else {
            return 1.0
        }
        return parsed
    }

    static func formatEstimatedCost(playCount: Int, pricePerTrack: String) -> String {
        let safeCount = max(0, playCount)
        let total = Double(safeCount) * resolvedUnitPrice(from: pricePerTrack)
        guard total.isFinite, let cents = Int(exactly: (total * 100.0).rounded()) else {
            return "¥\(safeCount)"
        }
        if cents % 100 == 0 {
            return "¥\(cents / 100)"
        }
        return String(format: "¥%.2f", Double(cents) / 100.0)
    }

    static func normalizedBarRatio(playCount: Int, maxPlayCount: Int) -> Double {
        guard maxPlayCount > 0 else { return 8.0 / 30.0 }
        return Swift.max(8.0 / 30.0, Swift.min(1.0, Double(max(0, playCount)) / Double(maxPlayCount)))
    }
}

// MARK: - 7. HomeLeaderboardCardLogic

struct HomeLeaderboardItem: Identifiable, Equatable, Hashable, Sendable {
    var id: Int { initialTab }
    let initialTab: Int
    let title: String
    let rank: Int
    let rankText: String
    let valueText: String

    var hasRank: Bool { rank > 0 }
}

enum HomeLeaderboardCardLogic {
    static func formatRank(_ rank: Int) -> String {
        rank > 0 ? "#\(rank)" : "—"
    }

    static func maimaiItems(
        ratingRank: MaimaiRatingRank,
        totalScoreRank: MaimaiTotalScoreRank,
        totalPlayedRank: MaimaiTotalPlayedRank,
        firstRank: MaimaiFirstRank
    ) -> [HomeLeaderboardItem] {
        [
            HomeLeaderboardItem(
                initialTab: 0,
                title: "Rating 排名",
                rank: ratingRank.rank,
                rankText: formatRank(ratingRank.rank),
                valueText: (ratingRank.rank > 0 || ratingRank.rating > 0)
                    ? HomeRedesignFormatting.groupedInteger(ratingRank.rating)
                    : "—"
            ),
            HomeLeaderboardItem(
                initialTab: 1,
                title: "总达成率",
                rank: totalScoreRank.rank,
                rankText: formatRank(totalScoreRank.rank),
                valueText: (totalScoreRank.rank > 0 || totalScoreRank.totalAchievements > 0)
                    ? "\(HomeRedesignFormatting.groupedDecimal(totalScoreRank.totalAchievements, fractionDigits: 2))%"
                    : "—"
            ),
            HomeLeaderboardItem(
                initialTab: 2,
                title: "游玩曲目数",
                rank: totalPlayedRank.rank,
                rankText: formatRank(totalPlayedRank.rank),
                valueText: (totalPlayedRank.rank > 0 || totalPlayedRank.totalPlayed > 0)
                    ? "\(HomeRedesignFormatting.groupedInteger(totalPlayedRank.totalPlayed)) 谱"
                    : "—"
            ),
            HomeLeaderboardItem(
                initialTab: 3,
                title: "榜一取得数",
                rank: firstRank.rank,
                rankText: formatRank(firstRank.rank),
                valueText: (firstRank.rank > 0 || firstRank.firstCount > 0)
                    ? "\(HomeRedesignFormatting.groupedInteger(firstRank.firstCount)) 首"
                    : "—"
            ),
        ]
    }

    static func chunithmItems(
        ratingRank: ChunithmRatingRank,
        totalScoreRank: ChunithmTotalScoreRank,
        totalPlayedRank: ChunithmTotalPlayedRank,
        firstRank: ChunithmFirstRank
    ) -> [HomeLeaderboardItem] {
        [
            HomeLeaderboardItem(
                initialTab: 0,
                title: "Rating 排名",
                rank: ratingRank.rank,
                rankText: formatRank(ratingRank.rank),
                valueText: (ratingRank.rank > 0 || ratingRank.rating > 0)
                    ? String(format: "%.2f", ratingRank.rating)
                    : "—"
            ),
            HomeLeaderboardItem(
                initialTab: 1,
                title: "总分排名",
                rank: totalScoreRank.rank,
                rankText: formatRank(totalScoreRank.rank),
                valueText: (totalScoreRank.rank > 0 || totalScoreRank.totalScore > 0)
                    ? HomeRedesignFormatting.groupedInteger(totalScoreRank.totalScore)
                    : "—"
            ),
            HomeLeaderboardItem(
                initialTab: 2,
                title: "游玩曲目数",
                rank: totalPlayedRank.rank,
                rankText: formatRank(totalPlayedRank.rank),
                valueText: (totalPlayedRank.rank > 0 || totalPlayedRank.totalPlayed > 0)
                    ? "\(HomeRedesignFormatting.groupedInteger(totalPlayedRank.totalPlayed)) 谱"
                    : "—"
            ),
            HomeLeaderboardItem(
                initialTab: 3,
                title: "榜一取得数",
                rank: firstRank.rank,
                rankText: formatRank(firstRank.rank),
                valueText: (firstRank.rank > 0 || firstRank.firstCount > 0)
                    ? "\(HomeRedesignFormatting.groupedInteger(firstRank.firstCount)) 首"
                    : "—"
            ),
        ]
    }
}

// MARK: - 8. HomeAttendanceReminderLogic

struct HomeAttendanceReminder: Equatable, Hashable, Sendable {
    let daysSinceLastPlayed: Int
    let lastPlayedDateText: String
}

enum HomeAttendanceReminderLogic {
    static func resolve(
        maiLatest: Int?,
        chuLatest: Int?,
        now: Int = Int(Date().timeIntervalSince1970),
        calendar: Calendar = .current
    ) -> HomeAttendanceReminder? {
        let validTimestamps = [maiLatest, chuLatest].compactMap { $0 }.filter { $0 > 0 }
        guard let latest = validTimestamps.max() else { return nil }
        let days = max(0, (now - latest) / 86_400)
        guard days > 0 else { return nil }
        let date = Date(timeIntervalSince1970: TimeInterval(latest))
        return HomeAttendanceReminder(
            daysSinceLastPlayed: days,
            lastPlayedDateText: HomeDeltaCardLogic.formatDateMonthDay(date, calendar: calendar)
        )
    }
}

// MARK: - 9. HomeRefreshPillAnchorLayout

/// Computes the overlay position of `HomeRefreshPill` directly beneath the top-right refresh button.
struct HomeRefreshPillAnchorLayout: Equatable, Hashable, Sendable {
    let isAnchored: Bool
    let topOffset: CGFloat
    let trailingPadding: CGFloat

    static func resolve(
        buttonFrame: CGRect,
        containerFrame: CGRect,
        verticalGap: CGFloat = 6,
        minimumTrailingPadding: CGFloat = 16,
        trailingOverhang: CGFloat = 28
    ) -> HomeRefreshPillAnchorLayout {
        guard buttonFrame.width > 0,
              buttonFrame.height > 0,
              containerFrame.width > 0,
              containerFrame.height > 0
        else {
            return HomeRefreshPillAnchorLayout(
                isAnchored: false,
                topOffset: verticalGap,
                trailingPadding: minimumTrailingPadding
            )
        }

        let topOffset = max(0, buttonFrame.maxY - containerFrame.minY + verticalGap)
        let trailingPadding = max(
            minimumTrailingPadding,
            containerFrame.maxX - buttonFrame.maxX - trailingOverhang
        )

        return HomeRefreshPillAnchorLayout(
            isAnchored: true,
            topOffset: topOffset,
            trailingPadding: trailingPadding
        )
    }
}
