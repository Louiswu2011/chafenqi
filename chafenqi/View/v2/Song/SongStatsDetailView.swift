//
//  SongStatsDetailView.swift
//  chafenqi
//

import SwiftUI

enum SongStatsTab: Int, CaseIterable, Identifiable, Hashable {
    case leaderboard = 0
    case stats = 1
    case history = 2

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .leaderboard: return "排行榜"
        case .stats: return "谱面分析"
        case .history: return "游玩记录"
        }
    }
}

/// Segmented pill bar; the thumb position is driven only by the active tab.
struct SongStatsSlidingTabBar: View {
    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .subheadline) private var barHeight: CGFloat = 36

    @Binding var activeTab: SongStatsTab

    var body: some View {
        let tabs = SongStatsTab.allCases
        let count = CGFloat(tabs.count)

        GeometryReader { proxy in
            let inset: CGFloat = 3
            let innerWidth = max(0, proxy.size.width - inset * 2)
            let segmentWidth = innerWidth / count

            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(.tertiarySystemFill))

                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(colorScheme == .dark ? Color(.secondarySystemGroupedBackground) : Color.white)
                    .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.30 : 0.10), radius: 3, y: 1)
                    .frame(width: max(0, segmentWidth), height: max(0, proxy.size.height - inset * 2))
                    .offset(x: inset + CGFloat(activeTab.rawValue) * segmentWidth)
                    .animation(.spring(response: 0.32, dampingFraction: 0.86), value: activeTab)

                HStack(spacing: 0) {
                    ForEach(tabs) { tab in
                        let selected = tab == activeTab
                        Button {
                            activeTab = tab
                        } label: {
                            Text(tab.title)
                                .font(.subheadline.weight(selected ? .semibold : .medium))
                                .foregroundStyle(selected ? Color.primary : Color.secondary)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .padding(inset)
            }
        }
        .frame(height: 36)
    }
}

/// Tap-to-switch 3-tab body (排行榜 / 谱面分析 / 游玩记录) used inside SongDetailView's persistent hero container.
struct SongStatsPagerContent: View {
    @ObservedObject var user: CFQNUser
    var maiSong: MaimaiSongData?
    var chuSong: ChunithmMusicData?

    let selectedLevelIndex: Int
    @Binding var activeTab: SongStatsTab

    var maiBestEntry: UserMaimaiBestScoreEntry?
    var chuBestEntry: UserChunithmBestScoreEntry?
    var maiRecordsForDiff: UserMaimaiRecentScores
    var chuRecordsForDiff: UserChunithmRecentScores
    var fallbackChuRecord: UserChunithmRecentScoreEntry? = nil

    @State private var maiStat = CFQMusicStat()
    @State private var chuStat = CFQMusicStat()
    @State private var chuLeaderboard: CFQChunithmLeaderboard = []
    @State private var maiLeaderboard: CFQMaimaiLeaderboard = []

    @State private var statLoadState: SongStatsLoadState = .loading
    @State private var leaderboardLoadState: SongStatsLoadState = .loading
    /// True once a load succeeded and no failure happened since; lets a difficulty switch keep stale content.
    @State private var statHasContent = false
    @State private var leaderboardHasContent = false
    @State private var handledRetryToken = 0
    // Successful results cached per song + difficulty (failures are never cached).
    @State private var statCache: [String: CFQMusicStat] = [:]
    @State private var maiLeaderboardCache: [String: CFQMaimaiLeaderboard] = [:]
    @State private var chuLeaderboardCache: [String: CFQChunithmLeaderboard] = [:]
    @State private var retryToken = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        user: CFQNUser,
        maiSong: MaimaiSongData?,
        chuSong: ChunithmMusicData?,
        selectedLevelIndex: Int,
        activeTab: Binding<SongStatsTab>,
        maiBestEntry: UserMaimaiBestScoreEntry?,
        chuBestEntry: UserChunithmBestScoreEntry?,
        maiRecordsForDiff: UserMaimaiRecentScores,
        chuRecordsForDiff: UserChunithmRecentScores,
        fallbackChuRecord: UserChunithmRecentScoreEntry? = nil
    ) {
        self.user = user
        self.maiSong = maiSong
        self.chuSong = chuSong
        self.selectedLevelIndex = selectedLevelIndex
        self._activeTab = activeTab
        self.maiBestEntry = maiBestEntry
        self.chuBestEntry = chuBestEntry
        self.maiRecordsForDiff = maiRecordsForDiff
        self.chuRecordsForDiff = chuRecordsForDiff
        self.fallbackChuRecord = fallbackChuRecord
    }

    private var isMaimai: Bool {
        maiSong != nil
    }

    private var theme: SongGameTheme {
        SongGameTheme(isMaimai: isMaimai)
    }

    private var songTaskKey: String {
        if let maiSong {
            return "mai-\(maiSong.musicId)-\(maiSong.type)-\(selectedLevelIndex)"
        }
        if let chuSong {
            return "chu-\(chuSong.musicID)-\(selectedLevelIndex)"
        }
        return "none-\(selectedLevelIndex)"
    }

    private var leaderboardUserBest: SongLeaderboardSelfBest? {
        if isMaimai {
            guard let entry = maiBestEntry else { return nil }
            return SongLeaderboardSelfBest(
                scoreText: SongDetailLogic.formatMaimaiScore(entry.achievements),
                grade: entry.rateString
            )
        }
        guard let entry = chuBestEntry else { return nil }
        let idx = 13 - entry.rankIndex
        let grade = entry.rankIndex > 7 && chunithmRanks.indices.contains(idx) ? chunithmRanks[idx] : ""
        return SongLeaderboardSelfBest(
            scoreText: SongDetailLogic.formatChunithmScore(entry.score),
            grade: grade
        )
    }

    private var latestChuRecordForDiff: UserChunithmRecentScoreEntry? {
        if let matched = chuRecordsForDiff.sorted(by: { $0.timestamp > $1.timestamp }).first {
            return matched
        }
        if let fallbackChuRecord, fallbackChuRecord.levelIndex == selectedLevelIndex {
            return fallbackChuRecord
        }
        return nil
    }

    private var statPresentation: SongStatsLoadPresentation {
        SongStatsLoadPresentation.resolve(
            hasCache: statCache[songTaskKey] != nil,
            hasPreviousContent: statHasContent,
            state: statLoadState
        )
    }

    private var leaderboardPresentation: SongStatsLoadPresentation {
        let cached = isMaimai
            ? maiLeaderboardCache[songTaskKey] != nil
            : chuLeaderboardCache[songTaskKey] != nil
        return SongStatsLoadPresentation.resolve(
            hasCache: cached,
            hasPreviousContent: leaderboardHasContent,
            state: leaderboardLoadState
        )
    }

    var body: some View {
        let key = songTaskKey
        let shownStat = statCache[key] ?? (isMaimai ? maiStat : chuStat)
        let shownMaiLeaderboard = maiLeaderboardCache[key] ?? maiLeaderboard
        let shownChuLeaderboard = chuLeaderboardCache[key] ?? chuLeaderboard

        VStack(spacing: 0) {
            SongStatsSlidingTabBar(activeTab: $activeTab)
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
                .frame(maxWidth: 680)

            ZStack {
                switch activeTab {
                case .leaderboard:
                    SongLeaderboardView(
                        presentation: leaderboardPresentation,
                        username: user.username,
                        maiLeaderboard: isMaimai ? shownMaiLeaderboard : nil,
                        chuLeaderboard: isMaimai ? nil : shownChuLeaderboard,
                        theme: theme,
                        userBest: leaderboardUserBest,
                        onRetry: { retryToken += 1 }
                    )
                    .transition(.opacity)
                    #if DEBUG
                    .accessibilityIdentifier("songStats.leaderboard")
                    #endif
                case .stats:
                    SongStatView(
                        presentation: statPresentation,
                        maiStat: isMaimai ? shownStat : nil,
                        chuStat: isMaimai ? nil : shownStat,
                        maiEntry: maiBestEntry,
                        chuEntry: latestChuRecordForDiff,
                        chuBestEntry: chuBestEntry,
                        chuSong: chuSong,
                        maiSong: maiSong,
                        diff: selectedLevelIndex,
                        onRetry: { retryToken += 1 }
                    )
                    .transition(.opacity)
                    #if DEBUG
                    .accessibilityIdentifier("songStats.statistics")
                    #endif
                case .history:
                    SongEntryListView(
                        user: user,
                        maiRecords: isMaimai ? maiRecordsForDiff : nil,
                        chuRecords: isMaimai ? nil : chuRecordsForDiff,
                        theme: theme,
                        maiBestScore: maiBestEntry?.achievements,
                        chuBestScore: chuBestEntry.map { Double($0.score) }
                    )
                    .transition(.opacity)
                    #if DEBUG
                    .accessibilityIdentifier("songStats.records")
                    #endif
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.easeInOut(duration: reduceMotion ? 0.12 : 0.2), value: activeTab)
        }
        .task(id: "\(songTaskKey)-\(retryToken)") {
            await loadStatsAndLeaderboard()
        }
    }

    private func loadStatsAndLeaderboard() async {
        let key = songTaskKey
        let force = retryToken != handledRetryToken
        handledRetryToken = retryToken
        let token = user.jwtToken
        let level = selectedLevelIndex

        let needStat = force || statCache[key] == nil
        let needLeaderboard = force || (isMaimai ? maiLeaderboardCache[key] == nil : chuLeaderboardCache[key] == nil)

        // Cache hits: show cached data without a request or spinner.
        if !needStat, let cached = statCache[key] {
            if isMaimai { maiStat = cached } else { chuStat = cached }
            statLoadState = .loaded
            statHasContent = true
        }
        if !needLeaderboard {
            if isMaimai, let cached = maiLeaderboardCache[key] { maiLeaderboard = cached }
            if !isMaimai, let cached = chuLeaderboardCache[key] { chuLeaderboard = cached }
            leaderboardLoadState = .loaded
            leaderboardHasContent = true
        }
        guard needStat || needLeaderboard else { return }
        if needStat { statLoadState = .loading }
        if needLeaderboard { leaderboardLoadState = .loading }

        if let song = chuSong {
            async let statTask: Result<CFQMusicStat, Error>? = needStat
                ? Self.capture { try await CFQStatsServer.fetchMusicStat(authToken: token, mode: 0, musicId: song.musicID, diffIndex: level) }
                : nil
            async let leaderboardTask: Result<CFQChunithmLeaderboard, Error>? = needLeaderboard
                ? Self.capture { try await CFQStatsServer.fetchChunithmLeaderboard(authToken: token, musicId: song.musicID, diffIndex: level) }
                : nil
            let (statResult, leaderboardResult) = await (statTask, leaderboardTask)
            guard !Task.isCancelled else { return }
            if let statResult {
                apply(statResult, state: &statLoadState, hasContent: &statHasContent) { chuStat = $0; statCache[key] = $0 }
            }
            if let leaderboardResult {
                apply(leaderboardResult, state: &leaderboardLoadState, hasContent: &leaderboardHasContent) { chuLeaderboard = $0; chuLeaderboardCache[key] = $0 }
            }
        } else if let song = maiSong {
            async let statTask: Result<CFQMusicStat, Error>? = needStat
                ? Self.capture { try await CFQStatsServer.fetchMusicStat(authToken: token, mode: 1, musicId: song.coverId, diffIndex: level, type: song.type) }
                : nil
            async let leaderboardTask: Result<CFQMaimaiLeaderboard, Error>? = needLeaderboard
                ? Self.capture { try await CFQStatsServer.fetchMaimaiLeaderboard(authToken: token, musicId: song.musicId, type: song.type, diffIndex: level) }
                : nil
            let (statResult, leaderboardResult) = await (statTask, leaderboardTask)
            guard !Task.isCancelled else { return }
            if let statResult {
                apply(statResult, state: &statLoadState, hasContent: &statHasContent) { maiStat = $0; statCache[key] = $0 }
            }
            if let leaderboardResult {
                apply(leaderboardResult, state: &leaderboardLoadState, hasContent: &leaderboardHasContent) { maiLeaderboard = $0; maiLeaderboardCache[key] = $0 }
            }
        }
    }

    private static func capture<T>(_ work: () async throws -> T) async -> Result<T, Error> {
        do { return .success(try await work()) } catch { return .failure(error) }
    }

    /// Success -> loaded; failure -> failed; cancellation leaves the state unchanged.
    private func apply<T>(_ result: Result<T, Error>, state: inout SongStatsLoadState, hasContent: inout Bool, assign: (T) -> Void) {
        switch result {
        case .success(let value):
            assign(value)
            state = .loaded
            hasContent = true
        case .failure(let error):
            if let mapped = SongStatsLoadState.from(error: error) {
                state = mapped
                hasContent = false
            }
        }
    }
}
