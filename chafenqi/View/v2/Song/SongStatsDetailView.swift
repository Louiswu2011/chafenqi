//
//  SongStatsDetailView.swift
//  chafenqi
//

import SwiftUI
import AlertToast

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

private struct StatsPagerOffsetPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

/// Interactive segmented pill bar whose thumb tracks live swipe progress (0...2) 1:1 at 120fps.
struct SongStatsSlidingTabBar: View {
    @Environment(\.colorScheme) private var colorScheme

    @Binding var activeTab: SongStatsTab
    let progress: CGFloat
    let theme: SongGameTheme

    var body: some View {
        let tabs = SongStatsTab.allCases
        let count = CGFloat(tabs.count)
        let clamped = min(max(progress, 0), count - 1)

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
                    .offset(x: inset + clamped * segmentWidth)

                HStack(spacing: 0) {
                    ForEach(tabs) { tab in
                        let distance = abs(clamped - CGFloat(tab.rawValue))
                        let emphasis = max(0, 1 - distance)
                        Button {
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                                activeTab = tab
                            }
                        } label: {
                            Text(tab.title)
                                .font(.subheadline.weight(emphasis > 0.5 ? .semibold : .medium))
                                .foregroundStyle(
                                    emphasis > 0.5
                                        ? Color.primary
                                        : Color.secondary
                                )
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(inset)
            }
        }
        .frame(height: 36)
    }
}

/// Swipeable 3-tab body (排行榜 / 谱面分析 / 游玩记录) used inside SongDetailView's persistent hero container
/// and standalone SongStatsDetailView.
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

    @State private var doneLoadingStat = false
    @State private var doneLoadingLeaderboard = false
    @State private var pagerProgress: CGFloat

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
        self._pagerProgress = State(initialValue: CGFloat(activeTab.wrappedValue.rawValue))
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

    private var latestChuRecordForDiff: UserChunithmRecentScoreEntry? {
        if let matched = chuRecordsForDiff.sorted(by: { $0.timestamp > $1.timestamp }).first {
            return matched
        }
        if let fallbackChuRecord, fallbackChuRecord.levelIndex == selectedLevelIndex {
            return fallbackChuRecord
        }
        return nil
    }

    var body: some View {
        VStack(spacing: 0) {
            SongStatsSlidingTabBar(
                activeTab: $activeTab,
                progress: pagerProgress,
                theme: theme
            )
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
            .frame(maxWidth: 680)

            GeometryReader { pagerGeo in
                let pageWidth = max(1, pagerGeo.size.width)
                TabView(selection: $activeTab) {
                    SongLeaderboardView(
                        doneLoading: $doneLoadingLeaderboard,
                        username: user.username,
                        maiLeaderboard: isMaimai ? maiLeaderboard : nil,
                        chuLeaderboard: isMaimai ? nil : chuLeaderboard,
                        theme: theme
                    )
                    .background(
                        GeometryReader { pageGeo in
                            Color.clear.preference(
                                key: StatsPagerOffsetPreferenceKey.self,
                                value: -pageGeo.frame(in: .named("songStatsPagerSpace")).minX / pageWidth
                            )
                        }
                    )
                    .tag(SongStatsTab.leaderboard)
                    #if DEBUG
                    .accessibilityIdentifier("songStats.leaderboard")
                    #endif

                    SongStatView(
                        doneLoading: $doneLoadingStat,
                        maiStat: isMaimai ? maiStat : nil,
                        chuStat: isMaimai ? nil : chuStat,
                        maiEntry: maiBestEntry,
                        chuEntry: latestChuRecordForDiff,
                        chuBestEntry: chuBestEntry,
                        chuSong: chuSong,
                        maiSong: maiSong,
                        diff: selectedLevelIndex
                    )
                    .tag(SongStatsTab.stats)
                    #if DEBUG
                    .accessibilityIdentifier("songStats.statistics")
                    #endif

                    SongEntryListView(
                        user: user,
                        maiRecords: isMaimai ? maiRecordsForDiff : nil,
                        chuRecords: isMaimai ? nil : chuRecordsForDiff,
                        theme: theme
                    )
                    .tag(SongStatsTab.history)
                    #if DEBUG
                    .accessibilityIdentifier("songStats.records")
                    #endif
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .coordinateSpace(name: "songStatsPagerSpace")
                .onPreferenceChange(StatsPagerOffsetPreferenceKey.self) { rawProgress in
                    if rawProgress.isFinite {
                        pagerProgress = min(max(rawProgress, 0), 2)
                    }
                }
            }
        }
        .onChange(of: activeTab) { _, newTab in
            withAnimation(.spring(response: 0.28, dampingFraction: 0.88)) {
                pagerProgress = CGFloat(newTab.rawValue)
            }
        }
        .task(id: songTaskKey) {
            await loadStatsAndLeaderboard()
        }
    }

    private func loadStatsAndLeaderboard() async {
        doneLoadingStat = false
        doneLoadingLeaderboard = false

        if let song = chuSong {
            let level = selectedLevelIndex
            async let statTask = CFQStatsServer.fetchMusicStat(
                authToken: user.jwtToken,
                mode: 0,
                musicId: song.musicID,
                diffIndex: level
            )
            async let leaderboardTask = CFQStatsServer.fetchChunithmLeaderboard(
                authToken: user.jwtToken,
                musicId: song.musicID,
                diffIndex: level
            )
            let (stat, leaderboard) = await (statTask, leaderboardTask)
            guard !Task.isCancelled else { return }
            chuStat = stat
            chuLeaderboard = leaderboard
            doneLoadingStat = true
            doneLoadingLeaderboard = true
        } else if let song = maiSong {
            let level = selectedLevelIndex
            async let statTask = CFQStatsServer.fetchMusicStat(
                authToken: user.jwtToken,
                mode: 1,
                musicId: song.coverId,
                diffIndex: level,
                type: song.type
            )
            async let leaderboardTask = CFQStatsServer.fetchMaimaiLeaderboard(
                authToken: user.jwtToken,
                musicId: song.musicId,
                type: song.type,
                diffIndex: level
            )
            let (stat, leaderboard) = await (statTask, leaderboardTask)
            guard !Task.isCancelled else { return }
            maiStat = stat
            maiLeaderboard = leaderboard
            doneLoadingStat = true
            doneLoadingLeaderboard = true
        }
    }
}

/// Backward-compatible standalone entry shell.
struct SongStatsDetailView: View {
    var maiSong: MaimaiSongData?
    var chuSong: ChunithmMusicData?

    var maiRecord: UserMaimaiRecentScoreEntry?
    var chuRecord: UserChunithmRecentScoreEntry?

    var maiRecords: UserMaimaiRecentScores?
    var chuRecords: UserChunithmRecentScores?

    var diff: Int

    @ObservedObject var user: CFQNUser
    @ObservedObject private var alertToast = AlertToastModel.shared

    @Environment(\.colorScheme) private var colorScheme

    @StateObject private var coverLoader: CoverArtworkLoader
    @State private var selectedLevelIndex: Int
    @State private var activeTab: SongStatsTab = .leaderboard

    init(
        maiSong: MaimaiSongData? = nil,
        chuSong: ChunithmMusicData? = nil,
        maiRecord: UserMaimaiRecentScoreEntry? = nil,
        chuRecord: UserChunithmRecentScoreEntry? = nil,
        maiRecords: UserMaimaiRecentScores? = nil,
        chuRecords: UserChunithmRecentScores? = nil,
        diff: Int,
        user: CFQNUser
    ) {
        self.maiSong = maiSong
        self.chuSong = chuSong
        self.maiRecord = maiRecord
        self.chuRecord = chuRecord
        self.maiRecords = maiRecords
        self.chuRecords = chuRecords
        self.diff = diff
        self.user = user
        _selectedLevelIndex = State(initialValue: diff)

        let url: URL?
        if let maiSong {
            url = MaimaiDataGrabber.getSongCoverUrl(coverId: maiSong.coverId)
        } else if let chuSong {
            url = ChunithmDataGrabber.getSongCoverUrl(musicId: String(chuSong.musicID))
        } else {
            url = nil
        }
        _coverLoader = StateObject(wrappedValue: CoverArtworkLoader(initialURL: url))
    }

    private var theme: SongGameTheme {
        SongGameTheme(isMaimai: maiSong != nil)
    }

    private var coverURL: URL {
        if let maiSong {
            return MaimaiDataGrabber.getSongCoverUrl(coverId: maiSong.coverId)
        }
        if let chuSong {
            return ChunithmDataGrabber.getSongCoverUrl(musicId: String(chuSong.musicID))
        }
        return URL(string: "http://127.0.0.1")!
    }

    private var difficultyOptions: [SongDifficultyOption] {
        if let maiSong {
            return SongDifficultyOption.maimaiOptions(for: maiSong)
        }
        if let chuSong {
            return SongDifficultyOption.chunithmOptions(for: chuSong)
        }
        return []
    }

    private var currentOption: SongDifficultyOption? {
        difficultyOptions.first(where: { $0.levelIndex == selectedLevelIndex }) ?? difficultyOptions.first
    }

    private var shadowColor: Color {
        coverLoader.palette?.shadowColor(for: colorScheme) ?? theme.primaryColor(for: colorScheme)
    }

    private var title: String {
        maiSong?.title ?? chuSong?.title ?? ""
    }

    private var artist: String {
        maiSong?.basicInfo.artist ?? chuSong?.artist ?? ""
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color(.systemGroupedBackground)
                .ignoresSafeArea()

            CoverAmbientHeaderBackground(
                ambientImage: coverLoader.ambientImage,
                palette: coverLoader.palette,
                theme: theme,
                height: 240
            )

            VStack(spacing: 0) {
                HStack(alignment: .center, spacing: 14) {
                    SongArtworkView(
                        image: coverLoader.image,
                        size: 64,
                        cornerRadius: 14,
                        shadowColor: shadowColor,
                        isCompact: true
                    )

                    VStack(alignment: .leading, spacing: 4) {
                        Text(title)
                            .font(.headline.bold())
                            .lineLimit(2)
                            .minimumScaleFactor(0.85)
                        Text(artist)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        if let currentOption {
                            SongDifficultyPill(option: currentOption, theme: theme)
                                .padding(.top, 2)
                        }
                    }

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 12)
                .frame(maxWidth: 680)

                SongStatsPagerContent(
                    user: user,
                    maiSong: maiSong,
                    chuSong: chuSong,
                    selectedLevelIndex: selectedLevelIndex,
                    activeTab: $activeTab,
                    maiBestEntry: maiSong.flatMap { s in
                        user.maimai.best.first { $0.associatedSong?.musicId == s.musicId && $0.levelIndex == selectedLevelIndex }
                    },
                    chuBestEntry: chuSong.flatMap { s in
                        user.chunithm.best.first { $0.associatedSong?.musicID == s.musicID && $0.levelIndex == selectedLevelIndex }
                    },
                    maiRecordsForDiff: maiSong.map { s in
                        user.maimai.recent.filter { $0.associatedSong?.musicId == s.musicId && $0.levelIndex == selectedLevelIndex }
                    } ?? [],
                    chuRecordsForDiff: chuSong.map { s in
                        user.chunithm.recent.filter { $0.associatedSong?.musicID == s.musicID && $0.levelIndex == selectedLevelIndex }
                    } ?? [],
                    fallbackChuRecord: chuRecord
                )
            }
        }
        .navigationTitle("排行与分析")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    ForEach(difficultyOptions) { option in
                        Button {
                            selectedLevelIndex = option.levelIndex
                        } label: {
                            if option.levelIndex == selectedLevelIndex {
                                Label("\(option.fullName) \(option.displayValue)", systemImage: "checkmark")
                            } else {
                                Text("\(option.fullName) \(option.displayValue)")
                            }
                        }
                    }
                } label: {
                    HeroToolbarCircleLabel(
                        systemName: "slider.horizontal.3",
                        tint: theme.primaryColor(for: colorScheme)
                    )
                }
            }
        }
        .task(id: coverURL) {
            await coverLoader.load(url: coverURL)
        }
    }
}
