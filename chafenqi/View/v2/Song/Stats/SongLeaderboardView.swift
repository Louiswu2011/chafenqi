//
//  SongLeaderboardView.swift
//  chafenqi
//

import SwiftUI

struct SongLeaderboardView: View {
    @Binding var doneLoading: Bool
    var username: String

    var maiLeaderboard: CFQMaimaiLeaderboard?
    var chuLeaderboard: CFQChunithmLeaderboard?
    var theme: SongGameTheme? = nil

    private var resolvedTheme: SongGameTheme {
        if let theme { return theme }
        return maiLeaderboard != nil ? .maimai : .chunithm
    }

    var body: some View {
        Group {
            if !doneLoading {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("加载排行榜中…")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let leaderboard = chuLeaderboard {
                if leaderboard.isEmpty {
                    emptyLeaderboardView
                        .analyticsScreen(name: "chunithm_leaderboard_screen")
                } else {
                    ChunithmLeaderboardView(
                        leaderboard: leaderboard,
                        username: username,
                        theme: resolvedTheme
                    )
                    .analyticsScreen(name: "chunithm_leaderboard_screen")
                }
            } else if let leaderboard = maiLeaderboard {
                if leaderboard.isEmpty {
                    emptyLeaderboardView
                        .analyticsScreen(name: "maimai_leaderboard_screen")
                } else {
                    MaimaiLeaderboardView(
                        leaderboard: leaderboard,
                        username: username,
                        theme: resolvedTheme
                    )
                    .analyticsScreen(name: "maimai_leaderboard_screen")
                }
            } else {
                emptyLeaderboardView
            }
        }
    }

    private var emptyLeaderboardView: some View {
        ContentUnavailableView(
            "暂无排行记录",
            systemImage: "trophy",
            description: Text("还没有人游玩过该难度，快来争当第一名吧。")
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct LeaderboardRankBadge: View {
    let rank: Int

    private var medalColor: Color? {
        switch rank {
        case 1: return leaderboardGoldColor
        case 2: return SongRGBColor(hex: 0x8E8E93).swiftUIColor
        case 3: return SongRGBColor(hex: 0xA05A2C).swiftUIColor
        default: return nil
        }
    }

    var body: some View {
        if let medalColor {
            Text(verbatim: "#\(rank)")
                .font(.caption.weight(.bold).monospacedDigit())
                .foregroundStyle(.white)
                .frame(minWidth: 34, minHeight: 24)
                .padding(.horizontal, 6)
                .background(Capsule().fill(medalColor))
        } else {
            Text(verbatim: "#\(rank)")
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(minWidth: 46, alignment: .leading)
        }
    }
}

private struct LeaderboardPinnedSelfBar: View {
    @Environment(\.colorScheme) private var colorScheme

    let rank: Int
    let displayName: String
    let scoreText: String
    let grade: String
    let gapText: String?
    let theme: SongGameTheme

    var body: some View {
        let cardShape = RoundedRectangle(cornerRadius: 18, style: .continuous)

        HStack(spacing: 12) {
            LeaderboardRankBadge(rank: rank)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(displayName)
                        .font(.subheadline.weight(.bold))
                        .lineLimit(1)
                    Text("我")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(theme.primaryColor(for: colorScheme))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(theme.softTintColor(for: colorScheme)))
                }
                if let gapText {
                    Text(gapText)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 8)

            Text(scoreText)
                .font(.subheadline.weight(.bold).monospacedDigit())
            if !grade.isEmpty {
                SongGradeBadge(grade: grade)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background {
            cardShape
                .fill(.ultraThinMaterial)
                .overlay {
                    cardShape.fill(
                        theme.primaryColor(for: colorScheme)
                            .opacity(colorScheme == .dark ? 0.10 : 0.06)
                    )
                }
                .overlay {
                    cardShape.strokeBorder(
                        colorScheme == .dark
                            ? Color.white.opacity(0.20)
                            : Color.black.opacity(0.08),
                        lineWidth: 0.6
                    )
                }
        }
        .shadow(
            color: Color.black.opacity(colorScheme == .dark ? 0.45 : 0.14),
            radius: 14,
            x: 0,
            y: 6
        )
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 12)
        .frame(maxWidth: 680)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(
                stops: [
                    .init(color: Color(.systemGroupedBackground).opacity(0.0), location: 0.0),
                    .init(color: Color(.systemGroupedBackground).opacity(0.75), location: 0.42),
                    .init(color: Color(.systemGroupedBackground).opacity(0.95), location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)
        )
    }
}

struct MaimaiLeaderboardView: View {
    @Environment(\.colorScheme) private var colorScheme

    var leaderboard: CFQMaimaiLeaderboard
    var username: String
    var theme: SongGameTheme = .maimai

    private var userRank: Int? {
        SongStatsSummary.findUserRank(
            usernames: leaderboard.map(\.username),
            currentUsername: username
        )
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(Array(leaderboard.enumerated()), id: \.offset) { index, item in
                    MaimaiLeaderboardItemView(
                        index: index,
                        item: item,
                        shouldHighlight: item.username == username,
                        theme: theme
                    )
                    if index < leaderboard.count - 1 {
                        Divider()
                            .padding(.leading, 68)
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
            )
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 20)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom) {
            if let rank = userRank, leaderboard.indices.contains(rank - 1) {
                let entry = leaderboard[rank - 1]
                let displayName = (entry.nickname.isEmpty ? entry.username : entry.nickname)
                    .transformingHalfwidthFullwidth()
                let topGap: String? = rank > 1
                    ? leaderboard.first.map { String(format: "距榜首 -%.4f%%", max(0, $0.achievements - entry.achievements)) }
                    : nil
                LeaderboardPinnedSelfBar(
                    rank: rank,
                    displayName: displayName,
                    scoreText: SongDetailLogic.formatMaimaiScore(entry.achievements),
                    grade: entry.rateString,
                    gapText: topGap,
                    theme: theme
                )
            }
        }
    }
}

struct MaimaiLeaderboardItemView: View {
    @Environment(\.colorScheme) private var colorScheme

    var index: Int
    var item: CFQMaimaiLeaderboardEntry
    var shouldHighlight: Bool
    var theme: SongGameTheme = .maimai

    var body: some View {
        let displayName = (item.nickname.isEmpty ? item.username : item.nickname)
            .transformingHalfwidthFullwidth()

        HStack(spacing: 12) {
            LeaderboardRankBadge(rank: index + 1)
                .frame(width: 46, alignment: .leading)

            HStack(spacing: 6) {
                Text(displayName)
                    .font(shouldHighlight ? .subheadline.weight(.bold) : .subheadline.weight(.medium))
                    .lineLimit(1)
                if shouldHighlight {
                    Text("我")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(theme.primaryColor(for: colorScheme))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(theme.softTintColor(for: colorScheme)))
                }
            }

            Spacer(minLength: 8)

            Text(SongDetailLogic.formatMaimaiScore(item.achievements))
                .font(.subheadline.weight(shouldHighlight ? .bold : .semibold).monospacedDigit())

            SongGradeBadge(grade: item.rateString)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(shouldHighlight ? theme.softTintColor(for: colorScheme).opacity(0.65) : .clear)
    }
}

struct ChunithmLeaderboardView: View {
    var leaderboard: CFQChunithmLeaderboard
    var username: String
    var theme: SongGameTheme = .chunithm

    private var userRank: Int? {
        SongStatsSummary.findUserRank(
            usernames: leaderboard.map(\.username),
            currentUsername: username
        )
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(Array(leaderboard.enumerated()), id: \.offset) { index, item in
                    ChunithmLeaderboardItemView(
                        index: index,
                        item: item,
                        shouldHighlight: item.username == username,
                        theme: theme
                    )
                    if index < leaderboard.count - 1 {
                        Divider()
                            .padding(.leading, 68)
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
            )
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 20)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom) {
            if let rank = userRank, leaderboard.indices.contains(rank - 1) {
                let entry = leaderboard[rank - 1]
                let displayName = (entry.nickname.isEmpty ? entry.username : entry.nickname)
                    .transformingHalfwidthFullwidth()
                let rankStr = chunithmGradeString(for: entry)
                let topGap: String? = rank > 1
                    ? leaderboard.first.map { "距榜首 -\(SongDetailLogic.formatChunithmScore(max(0, $0.score - entry.score)))" }
                    : nil
                LeaderboardPinnedSelfBar(
                    rank: rank,
                    displayName: displayName,
                    scoreText: SongDetailLogic.formatChunithmScore(entry.score),
                    grade: rankStr,
                    gapText: topGap,
                    theme: theme
                )
            }
        }
    }

    private func chunithmGradeString(for entry: CFQChunithmLeaderboardEntry) -> String {
        let idx = 13 - entry.rankIndex
        if entry.rankIndex > 7, chunithmRanks.indices.contains(idx) {
            return chunithmRanks[idx]
        }
        return ""
    }
}

struct ChunithmLeaderboardItemView: View {
    @Environment(\.colorScheme) private var colorScheme

    var index: Int
    var item: CFQChunithmLeaderboardEntry
    var shouldHighlight: Bool
    var theme: SongGameTheme = .chunithm

    private var gradeString: String? {
        let idx = 13 - item.rankIndex
        guard item.rankIndex > 7, chunithmRanks.indices.contains(idx) else { return nil }
        return chunithmRanks[idx]
    }

    var body: some View {
        let displayName = (item.nickname.isEmpty ? item.username : item.nickname)
            .transformingHalfwidthFullwidth()

        HStack(spacing: 12) {
            LeaderboardRankBadge(rank: index + 1)
                .frame(width: 46, alignment: .leading)

            HStack(spacing: 6) {
                Text(displayName)
                    .font(shouldHighlight ? .subheadline.weight(.bold) : .subheadline.weight(.medium))
                    .lineLimit(1)
                if shouldHighlight {
                    Text("我")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(theme.primaryColor(for: colorScheme))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(theme.softTintColor(for: colorScheme)))
                }
            }

            Spacer(minLength: 8)

            Text(SongDetailLogic.formatChunithmScore(item.score))
                .font(.subheadline.weight(shouldHighlight ? .bold : .semibold).monospacedDigit())

            if let gradeString {
                SongGradeBadge(grade: gradeString)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(shouldHighlight ? theme.softTintColor(for: colorScheme).opacity(0.65) : .clear)
    }
}
