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

struct SongStatsWorkspaceView: View {
    @Environment(\.colorScheme) private var colorScheme

    @ObservedObject var user: CFQNUser
    var maiSong: MaimaiSongData?
    var chuSong: ChunithmMusicData?

    let difficultyOptions: [SongDifficultyOption]
    @Binding var selectedLevelIndex: Int
    @Binding var activeTab: SongStatsTab

    let coverImage: UIImage?
    let coverURL: URL
    let shadowColor: Color
    let heroNamespace: Namespace.ID
    let reduceMotion: Bool

    var fallbackChuRecord: UserChunithmRecentScoreEntry? = nil
    var onCopyTitle: () -> Void
    var onSaveCover: () -> Void

    @State private var maiStat = CFQMusicStat()
    @State private var chuStat = CFQMusicStat()
    @State private var chuLeaderboard: CFQChunithmLeaderboard = []
    @State private var maiLeaderboard: CFQMaimaiLeaderboard = []

    @State private var doneLoadingStat = false
    @State private var doneLoadingLeaderboard = false

    private var isMaimai: Bool {
        maiSong != nil
    }

    private var theme: SongGameTheme {
        SongGameTheme(isMaimai: isMaimai)
    }

    private var title: String {
        maiSong?.title ?? chuSong?.title ?? ""
    }

    private var artist: String {
        maiSong?.basicInfo.artist ?? chuSong?.artist ?? ""
    }

    private var currentOption: SongDifficultyOption? {
        difficultyOptions.first(where: { $0.levelIndex == selectedLevelIndex }) ?? difficultyOptions.first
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

    private var maiBestEntry: UserMaimaiBestScoreEntry? {
        guard let song = maiSong else { return nil }
        return user.maimai.best.first {
            $0.associatedSong?.musicId == song.musicId && $0.levelIndex == selectedLevelIndex
        }
    }

    private var chuBestEntry: UserChunithmBestScoreEntry? {
        guard let song = chuSong else { return nil }
        return user.chunithm.best.first {
            $0.associatedSong?.musicID == song.musicID && $0.levelIndex == selectedLevelIndex
        }
    }

    private var maiRecordsForDiff: UserMaimaiRecentScores {
        guard let song = maiSong else { return [] }
        return user.maimai.recent.filter {
            $0.associatedSong?.musicId == song.musicId && $0.levelIndex == selectedLevelIndex
        }
    }

    private var chuRecordsForDiff: UserChunithmRecentScores {
        guard let song = chuSong else { return [] }
        return user.chunithm.recent.filter {
            $0.associatedSong?.musicID == song.musicID && $0.levelIndex == selectedLevelIndex
        }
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
            compactHeader
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 12)
                .frame(maxWidth: 680)

            Picker("", selection: $activeTab) {
                ForEach(SongStatsTab.allCases) { tab in
                    Text(tab.title).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
            .frame(maxWidth: 680)
            .transition(.opacity)

            Group {
                switch activeTab {
                case .leaderboard:
                    SongLeaderboardView(
                        doneLoading: $doneLoadingLeaderboard,
                        username: user.username,
                        maiLeaderboard: isMaimai ? maiLeaderboard : nil,
                        chuLeaderboard: isMaimai ? nil : chuLeaderboard,
                        theme: theme
                    )
                    #if DEBUG
                    .accessibilityIdentifier("songStats.leaderboard")
                    #endif
                case .stats:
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
                    #if DEBUG
                    .accessibilityIdentifier("songStats.statistics")
                    #endif
                case .history:
                    SongEntryListView(
                        user: user,
                        maiRecords: isMaimai ? maiRecordsForDiff : nil,
                        chuRecords: isMaimai ? nil : chuRecordsForDiff,
                        theme: theme
                    )
                    #if DEBUG
                    .accessibilityIdentifier("songStats.records")
                    #endif
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .transition(.opacity)
            .animation(.easeInOut(duration: 0.18), value: activeTab)
        }
        .task(id: songTaskKey) {
            await loadStatsAndLeaderboard()
        }
    }

    private var compactHeader: some View {
        HStack(alignment: .center, spacing: 14) {
            SongArtworkView(
                image: coverImage,
                cornerRadius: 14,
                shadowColor: shadowColor,
                isCompact: true
            )
            .heroMatched("cover", in: heroNamespace, properties: .frame, enabled: !reduceMotion)
            .frame(width: 64, height: 64)
            .zIndex(10)
            .contextMenu {
                Button(action: onSaveCover) {
                    Label("保存到相册", systemImage: "square.and.arrow.down")
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline.bold())
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .heroMatched("title", in: heroNamespace, properties: .position, enabled: !reduceMotion)
                    .contextMenu {
                        Button(action: onCopyTitle) {
                            Label("复制曲名", systemImage: "doc.on.doc")
                        }
                    }

                Text(artist)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .heroMatched("artist", in: heroNamespace, properties: .position, enabled: !reduceMotion)

                if let currentOption {
                    SongDifficultyPill(option: currentOption, theme: theme)
                        .padding(.top, 2)
                        .heroMatched("diff", in: heroNamespace, properties: .frame, enabled: !reduceMotion)
                }
            }

            Spacer(minLength: 0)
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @StateObject private var coverLoader = CoverArtworkLoader()
    @Namespace private var localNamespace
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

    private var shadowColor: Color {
        coverLoader.palette?.shadowColor(for: colorScheme) ?? theme.primaryColor(for: colorScheme)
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

            SongStatsWorkspaceView(
                user: user,
                maiSong: maiSong,
                chuSong: chuSong,
                difficultyOptions: difficultyOptions,
                selectedLevelIndex: $selectedLevelIndex,
                activeTab: $activeTab,
                coverImage: coverLoader.image,
                coverURL: coverURL,
                shadowColor: shadowColor,
                heroNamespace: localNamespace,
                reduceMotion: reduceMotion,
                fallbackChuRecord: chuRecord,
                onCopyTitle: {
                    let title = maiSong?.title ?? chuSong?.title ?? ""
                    guard !title.isEmpty else { return }
                    UIPasteboard.general.string = title
                    alertToast.toast = AlertToast(displayMode: .hud, type: .complete(.green), title: "已复制到剪贴板")
                },
                onSaveCover: {
                    Task {
                        if let image = await CoverImageStore.shared.image(for: coverURL) {
                            UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
                            alertToast.toast = AlertToast(displayMode: .hud, type: .complete(.green), title: "保存成功")
                        }
                    }
                }
            )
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
