//
//  SongLeaderboardView.swift
//  chafenqi
//

import SwiftUI

struct SongLeaderboardView: View {
    var presentation: SongStatsLoadPresentation
    var username: String

    var maiLeaderboard: CFQMaimaiLeaderboard?
    var chuLeaderboard: CFQChunithmLeaderboard?
    var theme: SongGameTheme? = nil
    var onRetry: () -> Void = {}

    private var resolvedTheme: SongGameTheme {
        if let theme { return theme }
        return maiLeaderboard != nil ? .maimai : .chunithm
    }

    var body: some View {
        Group {
            if presentation == .failed {
                SongStatsLoadFailedView(onRetry: onRetry)
            } else if presentation == .fullPageLoading {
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
        .songStatsRefreshing(presentation == .refreshing)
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
    @Environment(\.colorScheme) private var colorScheme

    let rank: Int
    var isSelf: Bool = false
    var theme: SongGameTheme = .maimai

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
                .font(.subheadline.weight(isSelf ? .bold : .semibold).monospacedDigit())
                .foregroundStyle(isSelf ? theme.primaryColor(for: colorScheme) : .secondary)
                .frame(minWidth: 44, alignment: .leading)
        }
    }
}

private struct LeaderboardPinnedSelfBar: View {
    @Environment(\.colorScheme) private var colorScheme

    let rank: Int
    let displayName: String
    let scoreText: String
    let grade: String
    let theme: SongGameTheme
    let onTap: () -> Void

    var body: some View {
        let cardShape = RoundedRectangle(cornerRadius: 18, style: .continuous)

        Button(action: onTap) {
            HStack(spacing: 10) {
                LeaderboardRankBadge(rank: rank, isSelf: true, theme: theme)
                    .fixedSize()

                Text(displayName)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 6) {
                    Text(scoreText)
                        .font(.subheadline.weight(.bold).monospacedDigit())
                        .foregroundStyle(.primary)
                    if !grade.isEmpty {
                        SongGradeBadge(grade: grade)
                    }
                }
                .fixedSize()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .background {
                cardShape
                    .fill(.ultraThinMaterial)
                    .overlay {
                        cardShape.fill(
                            theme.primaryColor(for: colorScheme)
                                .opacity(colorScheme == .dark ? 0.12 : 0.07)
                        )
                    }
                    .overlay {
                        cardShape.strokeBorder(
                            colorScheme == .dark
                                ? Color.white.opacity(0.22)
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
            .contentShape(cardShape)
        }
        .buttonStyle(.plain)
        .accessibilityHint("轻点定位到排行榜中的我的条目")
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
    var leaderboard: CFQMaimaiLeaderboard
    var username: String
    var theme: SongGameTheme = .maimai

    @State private var jumpTrigger = 0
    @State private var pulseSelfRow = false

    private var ranks: [Int] {
        SongStatsSummary.competitionRanks(scores: leaderboard.map(\.achievements))
    }

    private var userPosition: (index: Int, rank: Int)? {
        SongStatsSummary.findUserRank(
            usernames: leaderboard.map(\.username),
            scores: leaderboard.map(\.achievements),
            currentUsername: username
        )
    }

    var body: some View {
        ScrollViewReader { scrollProxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(leaderboard.enumerated()), id: \.offset) { index, item in
                        let isSelf = item.username == username
                        MaimaiLeaderboardItemView(
                            index: index,
                            rank: ranks.indices.contains(index) ? ranks[index] : index + 1,
                            item: item,
                            shouldHighlight: isSelf,
                            isPulsing: isSelf && pulseSelfRow,
                            theme: theme
                        )
                        .id(index)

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
                if let pos = userPosition, leaderboard.indices.contains(pos.index) {
                    let rank = pos.rank
                    let entry = leaderboard[pos.index]
                    let displayName = (entry.nickname.isEmpty ? entry.username : entry.nickname)
                        .transformingHalfwidthFullwidth()
                    LeaderboardPinnedSelfBar(
                        rank: rank,
                        displayName: displayName,
                        scoreText: SongDetailLogic.formatMaimaiScore(entry.achievements),
                        grade: entry.rateString,
                        theme: theme
                    ) {
                        jumpTrigger += 1
                        withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) {
                            scrollProxy.scrollTo(pos.index, anchor: .center)
                        }
                        triggerSelfPulse()
                    }
                }
            }
            .sensoryFeedback(.impact(weight: .light), trigger: jumpTrigger)
        }
    }

    private func triggerSelfPulse() {
        withAnimation(.easeInOut(duration: 0.22)) {
            pulseSelfRow = true
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 650_000_000)
            withAnimation(.easeOut(duration: 0.35)) {
                pulseSelfRow = false
            }
        }
    }
}

struct MaimaiLeaderboardItemView: View {
    @Environment(\.colorScheme) private var colorScheme

    var index: Int
    var rank: Int
    var item: CFQMaimaiLeaderboardEntry
    var shouldHighlight: Bool
    var isPulsing: Bool = false
    var theme: SongGameTheme = .maimai

    var body: some View {
        let displayName = (item.nickname.isEmpty ? item.username : item.nickname)
            .transformingHalfwidthFullwidth()

        HStack(spacing: 10) {
            LeaderboardRankBadge(rank: rank, isSelf: shouldHighlight, theme: theme)
                .frame(width: 44, alignment: .leading)

            Text(displayName)
                .font(shouldHighlight ? .subheadline.weight(.bold) : .subheadline.weight(.medium))
                .foregroundStyle(shouldHighlight ? theme.primaryColor(for: colorScheme) : .primary)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 6) {
                Text(SongDetailLogic.formatMaimaiScore(item.achievements))
                    .font(.subheadline.weight(shouldHighlight ? .bold : .semibold).monospacedDigit())

                SongGradeBadge(grade: item.rateString)
            }
            .fixedSize()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            shouldHighlight
                ? theme.softTintColor(for: colorScheme).opacity(isPulsing ? 1.4 : 0.72)
                : .clear
        )
    }
}

struct ChunithmLeaderboardView: View {
    var leaderboard: CFQChunithmLeaderboard
    var username: String
    var theme: SongGameTheme = .chunithm

    @State private var jumpTrigger = 0
    @State private var pulseSelfRow = false

    private var ranks: [Int] {
        SongStatsSummary.competitionRanks(scores: leaderboard.map { Double($0.score) })
    }

    private var userPosition: (index: Int, rank: Int)? {
        SongStatsSummary.findUserRank(
            usernames: leaderboard.map(\.username),
            scores: leaderboard.map { Double($0.score) },
            currentUsername: username
        )
    }

    var body: some View {
        ScrollViewReader { scrollProxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(leaderboard.enumerated()), id: \.offset) { index, item in
                        let isSelf = item.username == username
                        ChunithmLeaderboardItemView(
                            index: index,
                            rank: ranks.indices.contains(index) ? ranks[index] : index + 1,
                            item: item,
                            shouldHighlight: isSelf,
                            isPulsing: isSelf && pulseSelfRow,
                            theme: theme
                        )
                        .id(index)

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
                if let pos = userPosition, leaderboard.indices.contains(pos.index) {
                    let rank = pos.rank
                    let entry = leaderboard[pos.index]
                    let displayName = (entry.nickname.isEmpty ? entry.username : entry.nickname)
                        .transformingHalfwidthFullwidth()
                    let rankStr = chunithmGradeString(for: entry)
                    LeaderboardPinnedSelfBar(
                        rank: rank,
                        displayName: displayName,
                        scoreText: SongDetailLogic.formatChunithmScore(entry.score),
                        grade: rankStr,
                        theme: theme
                    ) {
                        jumpTrigger += 1
                        withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) {
                            scrollProxy.scrollTo(pos.index, anchor: .center)
                        }
                        triggerSelfPulse()
                    }
                }
            }
            .sensoryFeedback(.impact(weight: .light), trigger: jumpTrigger)
        }
    }

    private func triggerSelfPulse() {
        withAnimation(.easeInOut(duration: 0.22)) {
            pulseSelfRow = true
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 650_000_000)
            withAnimation(.easeOut(duration: 0.35)) {
                pulseSelfRow = false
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
    var rank: Int
    var item: CFQChunithmLeaderboardEntry
    var shouldHighlight: Bool
    var isPulsing: Bool = false
    var theme: SongGameTheme = .chunithm

    private var gradeString: String? {
        let idx = 13 - item.rankIndex
        guard item.rankIndex > 7, chunithmRanks.indices.contains(idx) else { return nil }
        return chunithmRanks[idx]
    }

    var body: some View {
        let displayName = (item.nickname.isEmpty ? item.username : item.nickname)
            .transformingHalfwidthFullwidth()

        HStack(spacing: 10) {
            LeaderboardRankBadge(rank: rank, isSelf: shouldHighlight, theme: theme)
                .frame(width: 44, alignment: .leading)

            Text(displayName)
                .font(shouldHighlight ? .subheadline.weight(.bold) : .subheadline.weight(.medium))
                .foregroundStyle(shouldHighlight ? theme.primaryColor(for: colorScheme) : .primary)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 6) {
                Text(SongDetailLogic.formatChunithmScore(item.score))
                    .font(.subheadline.weight(shouldHighlight ? .bold : .semibold).monospacedDigit())

                if let gradeString {
                    SongGradeBadge(grade: gradeString)
                }
            }
            .fixedSize()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            shouldHighlight
                ? theme.softTintColor(for: colorScheme).opacity(isPulsing ? 1.4 : 0.72)
                : .clear
        )
    }
}
