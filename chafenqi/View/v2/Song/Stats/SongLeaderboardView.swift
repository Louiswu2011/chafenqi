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
    /// The user's own best for this difficulty; shown as "未上榜" when the user is not on the board.
    var userBest: SongLeaderboardSelfBest? = nil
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
                        theme: resolvedTheme,
                        userBest: userBest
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
                        theme: resolvedTheme,
                        userBest: userBest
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

struct SongLeaderboardSelfBest: Equatable {
    let scoreText: String
    let grade: String
}

/// Cancellable pulse used when jumping to the user's own row.
@MainActor
private func runSelfRowPulse(isPulsing: Binding<Bool>, task: Binding<Task<Void, Never>?>) {
    task.wrappedValue?.cancel()
    withAnimation(.easeInOut(duration: 0.22)) {
        isPulsing.wrappedValue = true
    }
    task.wrappedValue = Task { @MainActor in
        do {
            try await Task.sleep(nanoseconds: 650_000_000)
        } catch {
            return
        }
        withAnimation(.easeOut(duration: 0.35)) {
            isPulsing.wrappedValue = false
        }
    }
}

struct LeaderboardRankBadge: View {
    @Environment(\.colorScheme) private var colorScheme

    let rank: Int
    var isSelf: Bool = false
    var theme: SongGameTheme = .maimai

    var body: some View {
        if let medal = SongRankMedalStyle.style(for: rank) {
            Text(verbatim: "#\(rank)")
                .font(.caption.weight(.bold).monospacedDigit())
                .foregroundStyle(medal.foreground.swiftUIColor)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(minWidth: 36, minHeight: 24)
                .padding(.horizontal, 4)
                .background(Capsule().fill(medal.background.swiftUIColor))
        } else {
            Text(verbatim: "#\(rank)")
                .font(.subheadline.weight(isSelf ? .bold : .semibold).monospacedDigit())
                .foregroundStyle(isSelf ? theme.primaryColor(for: colorScheme) : .secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(minWidth: 44, alignment: .leading)
        }
    }
}

private struct LeaderboardPinnedSelfBar: View {
    @Environment(\.colorScheme) private var colorScheme

    /// `nil` means the user is not on the board; the bar then shows their best and is not tappable.
    let rank: Int?
    let displayName: String
    let scoreText: String
    let grade: String
    let theme: SongGameTheme
    var onTap: (() -> Void)? = nil

    var body: some View {
        if let onTap, rank != nil {
            Button(action: onTap) { barContent }
                .buttonStyle(.plain)
                .accessibilityHint("轻点定位到排行榜中的我的条目")
                .modifier(LeaderboardPinnedBarChrome())
        } else {
            barContent
                .accessibilityElement(children: .combine)
                .modifier(LeaderboardPinnedBarChrome())
        }
    }

    private var barContent: some View {
        HStack(spacing: 10) {
                if let rank {
                    LeaderboardRankBadge(rank: rank, isSelf: true, theme: theme)
                        .frame(width: 44, alignment: .leading)

                    Text(displayName)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    Text("未上榜 · 我的最佳")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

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
            .modifier(LeaderboardFloatingCardStyle(theme: theme))
    }
}

/// Floating "my entry" card of the leaderboards: 18pt rounded, material with a faint theme tint, hairline
/// border and shadow. Shared by the song and the team leaderboard.
struct LeaderboardFloatingCardStyle: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    let theme: SongGameTheme

    func body(content: Content) -> some View {
        let cardShape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        content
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
}

/// Padding plus the fading backdrop under a floating leaderboard card (max width 680).
struct LeaderboardPinnedBarChrome: ViewModifier {
    func body(content: Content) -> some View {
        content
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

    var userBest: SongLeaderboardSelfBest? = nil

    @State private var jumpTrigger = 0
    @State private var pulseSelfRow = false
    @State private var pulseTask: Task<Void, Never>?
    @State private var isSelfRowVisible = false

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
        let ranks = ranks
        return ScrollViewReader { scrollProxy in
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
                        .onAppear { if isSelf { isSelfRowVisible = true } }
                        .onDisappear { if isSelf { isSelfRowVisible = false } }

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
                Group {
                    if let pos = userPosition, leaderboard.indices.contains(pos.index) {
                        if !isSelfRowVisible {
                            let entry = leaderboard[pos.index]
                            let displayName = (entry.nickname.isEmpty ? entry.username : entry.nickname)
                                .transformingHalfwidthFullwidth()
                            LeaderboardPinnedSelfBar(
                                rank: pos.rank,
                                displayName: displayName,
                                scoreText: SongDetailLogic.formatMaimaiScore(entry.achievements),
                                grade: entry.rateString,
                                theme: theme
                            ) {
                                jumpTrigger += 1
                                withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) {
                                    scrollProxy.scrollTo(pos.index, anchor: .center)
                                }
                                runSelfRowPulse(isPulsing: $pulseSelfRow, task: $pulseTask)
                            }
                            .transition(.opacity)
                        }
                    } else if let userBest {
                        LeaderboardPinnedSelfBar(
                            rank: nil,
                            displayName: "",
                            scoreText: userBest.scoreText,
                            grade: userBest.grade,
                            theme: theme
                        )
                        .transition(.opacity)
                    }
                }
                .animation(.easeInOut(duration: 0.2), value: isSelfRowVisible)
            }
            .onDisappear { pulseTask?.cancel() }
            .sensoryFeedback(.impact(weight: .light), trigger: jumpTrigger)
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
        .background {
            if shouldHighlight {
                ZStack {
                    theme.softTintColor(for: colorScheme).opacity(0.72)
                    theme.primaryColor(for: colorScheme)
                        .opacity(isPulsing ? (colorScheme == .dark ? 0.28 : 0.18) : 0)
                }
            }
        }
    }
}

struct ChunithmLeaderboardView: View {
    var leaderboard: CFQChunithmLeaderboard
    var username: String
    var theme: SongGameTheme = .chunithm

    var userBest: SongLeaderboardSelfBest? = nil

    @State private var jumpTrigger = 0
    @State private var pulseSelfRow = false
    @State private var pulseTask: Task<Void, Never>?
    @State private var isSelfRowVisible = false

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
        let ranks = ranks
        return ScrollViewReader { scrollProxy in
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
                        .onAppear { if isSelf { isSelfRowVisible = true } }
                        .onDisappear { if isSelf { isSelfRowVisible = false } }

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
                Group {
                    if let pos = userPosition, leaderboard.indices.contains(pos.index) {
                        if !isSelfRowVisible {
                            let entry = leaderboard[pos.index]
                            let displayName = (entry.nickname.isEmpty ? entry.username : entry.nickname)
                                .transformingHalfwidthFullwidth()
                            LeaderboardPinnedSelfBar(
                                rank: pos.rank,
                                displayName: displayName,
                                scoreText: SongDetailLogic.formatChunithmScore(entry.score),
                                grade: chunithmGradeString(for: entry),
                                theme: theme
                            ) {
                                jumpTrigger += 1
                                withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) {
                                    scrollProxy.scrollTo(pos.index, anchor: .center)
                                }
                                runSelfRowPulse(isPulsing: $pulseSelfRow, task: $pulseTask)
                            }
                            .transition(.opacity)
                        }
                    } else if let userBest {
                        LeaderboardPinnedSelfBar(
                            rank: nil,
                            displayName: "",
                            scoreText: userBest.scoreText,
                            grade: userBest.grade,
                            theme: theme
                        )
                        .transition(.opacity)
                    }
                }
                .animation(.easeInOut(duration: 0.2), value: isSelfRowVisible)
            }
            .onDisappear { pulseTask?.cancel() }
            .sensoryFeedback(.impact(weight: .light), trigger: jumpTrigger)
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
        .background {
            if shouldHighlight {
                ZStack {
                    theme.softTintColor(for: colorScheme).opacity(0.72)
                    theme.primaryColor(for: colorScheme)
                        .opacity(isPulsing ? (colorScheme == .dark ? 0.28 : 0.18) : 0)
                }
            }
        }
    }
}
