//
//  RecentDetail.swift
//  chafenqi
//
//  Created for chafenqi iOS 17 recent play redesign.
//

import SwiftUI
import AlertToast

private struct RecentShareItem: Identifiable {
    let id = UUID()
    let image: UIImage
    let summaryText: String
}

private struct RecentChuChartPreviewItem: Identifiable {
    let id = UUID()
    let image: UIImage
    let title: String
}

struct RecentDetail: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openURL) private var openURL

    @ObservedObject var user: CFQNUser
    var chuEntry: UserChunithmRecentScoreEntry? = nil
    var maiEntry: UserMaimaiRecentScoreEntry? = nil
    var hideSongInfo: Bool = false

    @ObservedObject private var alertToast = AlertToastModel.shared
    @StateObject private var coverLoader: CoverArtworkLoader

    @ScaledMetric(relativeTo: .largeTitle) private var heroScoreSize: CGFloat = 40

    // Pre-resolved immutable view data computed once in init
    private let resolvedMaiSong: MaimaiSongData?
    private let resolvedChuSong: ChunithmMusicData?
    private let coverURL: URL?
    private let songTaskIdentity: String
    private let title: String
    private let artist: String
    private let difficultyOption: SongDifficultyOption?
    private let chartTypeTag: (text: String, isDX: Bool)?
    private let playTimeText: String
    private let scoreText: String
    private let isNewRecord: Bool
    private let gradeText: String
    private let judgeBadgeText: String?
    private let syncBadgeText: String?
    private let clearBadgeText: String?
    private let maimaiJudgeSummary: MaimaiRecentJudgeSummary?
    private let maimaiSyncSummary: MaimaiSyncCompanionSummary?
    private let chunithmJudgeSummary: ChunithmRecentJudgeSummary?

    @State private var showLoss = false
    @State private var availablePreviewLevels: [Int]?
    @State private var showingMaimaiPreview = false
    @State private var showingUnavailablePreviewAlert = false
    @State private var isLoadingChuChart = false
    @State private var chuChartPreviewItem: RecentChuChartPreviewItem?
    @State private var isPreparingShare = false
    @State private var shareItem: RecentShareItem?

    private static let previewResourceStore = MaimaiPreviewResourceStore()
    private let grabber = ChartImageGrabber()

    init(
        user: CFQNUser,
        chuEntry: UserChunithmRecentScoreEntry? = nil,
        maiEntry: UserMaimaiRecentScoreEntry? = nil,
        hideSongInfo: Bool = false
    ) {
        self.user = user
        self.chuEntry = chuEntry
        self.maiEntry = maiEntry
        self.hideSongInfo = hideSongInfo

        if let entry = maiEntry {
            let song = RecentPlayLogic.resolveAssociatedMaimaiSong(
                for: entry,
                in: user.data.maimai.songlist
            )
            var enriched = entry
            if enriched.associatedSong == nil {
                enriched.associatedSong = song
            }

            let resolvedURL = song.map { MaimaiDataGrabber.getSongCoverUrl(coverId: $0.coverId) }
            self.resolvedMaiSong = song
            self.resolvedChuSong = nil
            self.coverURL = resolvedURL
            self.songTaskIdentity = song.map { "mai-\($0.musicId)-\($0.type)" } ?? "none"
            self.title = song?.title ?? "曲目 #\(entry.musicId)"
            self.artist = song?.basicInfo.artist ?? ""
            self.difficultyOption = RecentPlayLogic.maimaiDifficultyOption(for: enriched)
            self.chartTypeTag = RecentPlayLogic.maimaiChartTypeTag(for: entry.type)
            self.playTimeText = SongDetailLogic.relativeTimeText(from: entry.timestamp)
            self.scoreText = SongDetailLogic.formatMaimaiScore(entry.achievements)
            self.isNewRecord = entry.newRecord
            self.gradeText = entry.rateString.displayRate
            self.judgeBadgeText = SongDetailLogic.maimaiJudgeBadgeText(from: entry.judgeStatus)
            self.syncBadgeText = SongDetailLogic.maimaiSyncBadgeText(from: entry.syncStatus)
            self.clearBadgeText = nil
            self.maimaiJudgeSummary = MaimaiRecentJudgeSummary(
                entry: entry,
                chart: song?.charts[orNil: entry.levelIndex]
            )
            self.maimaiSyncSummary = MaimaiSyncCompanionSummary(entry: entry)
            self.chunithmJudgeSummary = nil
            _coverLoader = StateObject(wrappedValue: CoverArtworkLoader(initialURL: resolvedURL))
        } else if let entry = chuEntry {
            let song = RecentPlayLogic.resolveAssociatedChunithmSong(
                for: entry,
                in: user.data.chunithm.musics
            )
            var enriched = entry
            if enriched.associatedSong == nil {
                enriched.associatedSong = song
            }

            let musicID = song?.musicID ?? entry.musicId
            let resolvedURL = musicID > 0
                ? ChunithmDataGrabber.getSongCoverUrl(musicId: String(musicID))
                : nil

            self.resolvedMaiSong = nil
            self.resolvedChuSong = song
            self.coverURL = resolvedURL
            self.songTaskIdentity = song.map { "chu-\($0.musicID)" } ?? "none"
            self.title = song?.title ?? "曲目 #\(entry.musicId)"
            self.artist = song?.artist ?? ""
            self.difficultyOption = RecentPlayLogic.chunithmDifficultyOption(for: enriched)
            self.chartTypeTag = nil
            self.playTimeText = SongDetailLogic.relativeTimeText(from: entry.timestamp)
            self.scoreText = SongDetailLogic.formatChunithmScore(entry.score)
            self.isNewRecord = entry.newRecord
            self.gradeText = entry.grade.displayRate
            self.judgeBadgeText = SongDetailLogic.chunithmJudgeBadgeText(from: entry.judgeStatus)
            self.syncBadgeText = SongDetailLogic.chunithmChainBadgeText(from: entry.chainStatus)
            self.clearBadgeText = SongDetailLogic.chunithmClearBadgeText(from: entry.clearStatus)
            self.maimaiJudgeSummary = nil
            self.maimaiSyncSummary = nil
            self.chunithmJudgeSummary = ChunithmRecentJudgeSummary(entry: entry)
            _coverLoader = StateObject(wrappedValue: CoverArtworkLoader(initialURL: resolvedURL))
        } else {
            self.resolvedMaiSong = nil
            self.resolvedChuSong = nil
            self.coverURL = nil
            self.songTaskIdentity = "none"
            self.title = ""
            self.artist = ""
            self.difficultyOption = nil
            self.chartTypeTag = nil
            self.playTimeText = ""
            self.scoreText = ""
            self.isNewRecord = false
            self.gradeText = ""
            self.judgeBadgeText = nil
            self.syncBadgeText = nil
            self.clearBadgeText = nil
            self.maimaiJudgeSummary = nil
            self.maimaiSyncSummary = nil
            self.chunithmJudgeSummary = nil
            _coverLoader = StateObject(wrappedValue: CoverArtworkLoader(initialURL: nil))
        }
    }

    // MARK: - Derived Properties

    private var hasEntry: Bool {
        maiEntry != nil || chuEntry != nil
    }

    private var isMaimai: Bool {
        maiEntry != nil
    }

    private var theme: SongGameTheme {
        SongGameTheme(isMaimai: isMaimai)
    }

    private var hasAssociatedSong: Bool {
        resolvedMaiSong != nil || resolvedChuSong != nil
    }

    private var shadowColor: Color {
        coverLoader.palette?.shadowColor(for: colorScheme) ?? theme.primaryColor(for: colorScheme)
    }

    private var isDebugBuild: Bool {
        #if DEBUG
        true
        #else
        false
        #endif
    }

    private var maimaiPreviewUnavailableForEntry: Bool {
        guard let entry = maiEntry, let availablePreviewLevels else { return false }
        return !availablePreviewLevels.contains(entry.levelIndex)
    }

    private var shareFooterText: String {
        let nickname = isMaimai ? user.maimai.nickname : user.chunithm.nickname
        return RecentPlayLogic.shareFooterText(nickname: nickname, username: user.username)
    }

    // MARK: - Body

    var body: some View {
        ZStack(alignment: .top) {
            Color(.systemGroupedBackground)
                .ignoresSafeArea()

            if hasEntry {
                CoverAmbientHeaderBackground(
                    ambientImage: coverLoader.ambientImage,
                    palette: coverLoader.palette,
                    theme: theme,
                    height: 290
                )

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        compactHeroHeader
                        heroScoreBlock

                        if let maimaiJudgeSummary {
                            MaimaiRecentJudgeCard(
                                summary: maimaiJudgeSummary,
                                showLossToggle: true,
                                showLoss: $showLoss
                            )
                        }

                        if let maimaiSyncSummary {
                            MaimaiSyncCompanionCard(summary: maimaiSyncSummary)
                        }

                        if let chunithmJudgeSummary {
                            ChunithmRecentJudgeCard(summary: chunithmJudgeSummary)
                        }

                        if hasAssociatedSong {
                            quickActionsCard
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 32)
                    .frame(maxWidth: 680)
                    .frame(maxWidth: .infinity)
                }
            } else {
                ContentUnavailableView(
                    "暂无游玩详情",
                    systemImage: "music.note",
                    description: Text("请从最近动态列表中选择一条游玩记录查看详情")
                )
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            if hasEntry {
                ToolbarItem(placement: .topBarTrailing) {
                    HeroToolbarCircleButton(
                        systemName: "square.and.arrow.up",
                        isLoading: isPreparingShare,
                        accessibilityLabel: "分享成绩图",
                        action: shareScoreCard
                    )
                    .disabled(isPreparingShare)
                }
            }
        }
        .sheet(item: $shareItem) { item in
            ActivityViewController(activityItems: [item.summaryText, item.image])
        }
        .sheet(item: $chuChartPreviewItem) { item in
            RecentChuChartPreviewSheet(chartImage: item.image, title: item.title)
        }
        .fullScreenCover(isPresented: $showingMaimaiPreview) {
            if let song = resolvedMaiSong, let entry = maiEntry {
                MaimaiChartPreviewView(
                    params: MaimaiChartPreviewParams(
                        musicId: song.musicId,
                        type: song.type,
                        levelIndex: entry.levelIndex,
                        debug: isDebugBuild,
                        remote: true,
                        title: song.title
                    )
                )
            }
        }
        .alert("该难度暂无动态预览", isPresented: $showingUnavailablePreviewAlert) {
            Button("在 Bilibili 搜索谱面确认") {
                openBilibiliSearch()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("服务器暂未收录该难度的动态谱面，是否前往 Bilibili 搜索谱面确认？")
        }
        .task(id: coverURL) {
            guard hasEntry, let coverURL else { return }
            await coverLoader.load(url: coverURL)
        }
        .task(id: songTaskIdentity) {
            await loadMaimaiAvailabilityIfNeeded()
        }
        .toast(isPresenting: $alertToast.show) {
            alertToast.toast
        }
        .analyticsScreen(
            name: "recent_detail_screen",
            extraParameters: ["musicTitle": title, "mode": user.currentMode]
        )
    }

    // MARK: - Sections

    private var compactHeroHeader: some View {
        HStack(alignment: .center, spacing: 14) {
            SongArtworkView(
                image: coverLoader.image,
                size: 80,
                cornerRadius: 16,
                shadowColor: shadowColor,
                isCompact: true
            )
            .contextMenu {
                if coverURL != nil {
                    Button(action: saveCoverToPhotos) {
                        Label("保存到相册", systemImage: "square.and.arrow.down")
                    }
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.headline.bold())
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .contextMenu {
                        Button(action: copyTitle) {
                            Label("复制曲名", systemImage: "doc.on.doc")
                        }
                    }

                if !artist.isEmpty {
                    Text(artist)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                RecentFlowLayout(spacing: 6, lineSpacing: 4) {
                    if let difficultyOption {
                        SongDifficultyPill(
                            option: difficultyOption,
                            theme: theme,
                            showConstant: difficultyOption.displayValue != "-"
                        )
                    }
                    if let chartTypeTag {
                        SongMetaCapsule(
                            text: chartTypeTag.text,
                            isAccent: chartTypeTag.isDX,
                            theme: .maimai
                        )
                    }
                    if !playTimeText.isEmpty {
                        Text(playTimeText)
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 4)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var heroScoreBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(scoreText)
                .font(.system(size: heroScoreSize, weight: .bold, design: .rounded).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            RecentFlowLayout(spacing: 6, lineSpacing: 6) {
                if isNewRecord {
                    RecentNewRecordBadge()
                }
                if !gradeText.isEmpty {
                    SongGradeBadge(grade: gradeText)
                }
                if let clearBadgeText {
                    SongStatusBadge(text: clearBadgeText, style: .clear)
                }
                if let judgeBadgeText {
                    SongStatusBadge(text: judgeBadgeText, style: .judge)
                }
                if let syncBadgeText {
                    SongStatusBadge(text: syncBadgeText, style: .sync)
                }
            }
        }
    }

    private var quickActionsCard: some View {
        let previewTitle = "预览 \(difficultyOption?.fullName ?? "") 谱面"
            .replacingOccurrences(of: "  ", with: " ")

        return VStack(spacing: 0) {
            Button(action: handleChartPreviewTap) {
                HStack(spacing: 12) {
                    Image(systemName: "play.rectangle.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(theme.primaryColor(for: colorScheme))
                        .frame(width: 24)

                    Text(previewTitle)
                        .font(.body)
                        .foregroundStyle(.primary)

                    Spacer(minLength: 8)

                    if isLoadingChuChart {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isLoadingChuChart)

            if !hideSongInfo {
                Divider()
                    .padding(.leading, 52)

                if let maiSong = resolvedMaiSong, let entry = maiEntry {
                    NavigationLink {
                        SongDetailView(user: user, maiSong: maiSong, initialLevelIndex: entry.levelIndex)
                    } label: {
                        songDetailRowLabel
                    }
                    .buttonStyle(.plain)
                } else if let chuSong = resolvedChuSong, let entry = chuEntry {
                    NavigationLink {
                        SongDetailView(user: user, chuSong: chuSong, initialLevelIndex: entry.levelIndex)
                    } label: {
                        songDetailRowLabel
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var songDetailRowLabel: some View {
        HStack(spacing: 12) {
            Image(systemName: "music.note")
                .font(.body.weight(.semibold))
                .foregroundStyle(theme.primaryColor(for: colorScheme))
                .frame(width: 24)

            Text("前往歌曲详情")
                .font(.body)
                .foregroundStyle(.primary)

            Spacer(minLength: 8)

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .contentShape(Rectangle())
    }

    // MARK: - Actions

    private func loadMaimaiAvailabilityIfNeeded() async {
        availablePreviewLevels = nil
        guard let song = resolvedMaiSong else { return }
        if let availability = try? await Self.previewResourceStore.fetchAvailability() {
            guard !Task.isCancelled else { return }
            availablePreviewLevels = availability.levels(musicId: song.musicId) ?? []
        }
    }

    private func handleChartPreviewTap() {
        if isMaimai {
            if maimaiPreviewUnavailableForEntry {
                showingUnavailablePreviewAlert = true
            } else if resolvedMaiSong != nil {
                showingMaimaiPreview = true
            }
            return
        }

        guard let song = resolvedChuSong, let entry = chuEntry else { return }
        Task {
            isLoadingChuChart = true
            defer { isLoadingChuChart = false }
            do {
                let image = try await grabber.downloadChartImage(
                    musicId: String(song.musicID),
                    diffIndex: entry.levelIndex
                )
                guard !Task.isCancelled else { return }
                let diffName = difficultyOption?.fullName ?? ""
                let sheetTitle = diffName.isEmpty ? song.title : "\(song.title) · \(diffName)"
                chuChartPreviewItem = RecentChuChartPreviewItem(image: image, title: sheetTitle)
            } catch {
                guard !Task.isCancelled else { return }
                alertToast.toast = AlertToast(
                    displayMode: .hud,
                    type: .error(.red),
                    title: "暂无该难度谱面图"
                )
            }
        }
    }

    private func openBilibiliSearch() {
        let diffName = difficultyOption?.fullName
            ?? maimaiLevelLabel[maiEntry?.levelIndex ?? 3]
            ?? ""
        guard let url = SongDetailLogic.bilibiliSearchURL(
            title: title,
            difficultyLabel: diffName,
            isMaimai: isMaimai
        ) else {
            return
        }
        openURL(url)
    }

    private func copyTitle() {
        guard !title.isEmpty else { return }
        UIPasteboard.general.string = title
        alertToast.toast = AlertToast(
            displayMode: .hud,
            type: .complete(.green),
            title: "已复制到剪贴板"
        )
    }

    private func saveCoverToPhotos() {
        Task {
            var resolvedImage = coverLoader.image
            if resolvedImage == nil, let coverURL {
                resolvedImage = await CoverImageStore.shared.image(for: coverURL)
            }
            if let image = resolvedImage {
                UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
                alertToast.toast = AlertToast(
                    displayMode: .hud,
                    type: .complete(.green),
                    title: "保存成功"
                )
            } else {
                alertToast.toast = AlertToast(
                    displayMode: .hud,
                    type: .error(.red),
                    title: "封面尚未加载完成"
                )
            }
        }
    }

    @MainActor
    private func shareScoreCard() {
        guard hasEntry, !isPreparingShare else { return }
        isPreparingShare = true
        Task {
            defer { isPreparingShare = false }
            if (coverLoader.image == nil || coverLoader.palette == nil), let coverURL {
                await coverLoader.load(url: coverURL)
            }
            let card = RecentShareCardView(
                title: title,
                artist: artist,
                theme: theme,
                difficultyOption: difficultyOption,
                chartTypeTag: chartTypeTag,
                playTimeText: playTimeText,
                scoreText: scoreText,
                isNewRecord: isNewRecord,
                gradeText: gradeText,
                judgeBadgeText: judgeBadgeText,
                syncBadgeText: syncBadgeText,
                clearBadgeText: clearBadgeText,
                coverImage: coverLoader.image,
                ambientImage: coverLoader.ambientImage,
                palette: coverLoader.palette,
                maimaiJudge: maimaiJudgeSummary,
                maimaiSync: maimaiSyncSummary,
                chunithmJudge: chunithmJudgeSummary,
                showLoss: showLoss,
                footerText: shareFooterText
            )
            .environment(\.colorScheme, colorScheme)

            let renderer = ImageRenderer(content: card)
            renderer.scale = 3.0
            guard let image = renderer.uiImage else {
                alertToast.toast = AlertToast(
                    displayMode: .hud,
                    type: .error(.red),
                    title: "生成分享图失败"
                )
                return
            }
            shareItem = RecentShareItem(
                image: image,
                summaryText: "\(title) \(scoreText)"
            )
        }
    }
}

private struct RecentChuChartPreviewSheet: View {
    @Environment(\.dismiss) private var dismiss

    let chartImage: UIImage
    let title: String

    var body: some View {
        NavigationStack {
            SongChartView(chartImage: chartImage)
                .background(Color.black.ignoresSafeArea())
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("完成") {
                            dismiss()
                        }
                    }
                }
        }
    }
}

#Preview {
    NavigationStack {
        RecentDetail(user: CFQNUser())
    }
}
