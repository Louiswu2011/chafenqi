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

        let initialURL: URL?
        if let entry = maiEntry {
            let song = entry.associatedSong
                ?? user.data.maimai.songlist.first(where: { $0.musicId == entry.musicId })
            initialURL = MaimaiDataGrabber.getSongCoverUrl(coverId: song?.coverId ?? 0)
        } else if let entry = chuEntry {
            let song = entry.associatedSong
                ?? user.data.chunithm.musics.first(where: { $0.musicID == entry.musicId })
            let musicID = song?.musicID ?? entry.musicId
            initialURL = ChunithmDataGrabber.getSongCoverUrl(musicId: String(musicID))
        } else {
            initialURL = nil
        }

        _coverLoader = StateObject(wrappedValue: CoverArtworkLoader(initialURL: initialURL))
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

    private var associatedMaiSong: MaimaiSongData? {
        guard let entry = maiEntry else { return nil }
        return entry.associatedSong
            ?? user.data.maimai.songlist.first(where: { $0.musicId == entry.musicId })
    }

    private var associatedChuSong: ChunithmMusicData? {
        guard let entry = chuEntry else { return nil }
        return entry.associatedSong
            ?? user.data.chunithm.musics.first(where: { $0.musicID == entry.musicId })
    }

    private var hasAssociatedSong: Bool {
        associatedMaiSong != nil || associatedChuSong != nil
    }

    private var songTaskIdentity: String {
        if let song = associatedMaiSong {
            return "mai-\(song.musicId)-\(song.type)"
        }
        if let song = associatedChuSong {
            return "chu-\(song.musicID)"
        }
        return "none"
    }

    private var coverURL: URL {
        if maiEntry != nil {
            let coverID = associatedMaiSong?.coverId ?? 0
            return MaimaiDataGrabber.getSongCoverUrl(coverId: coverID)
        }
        if let entry = chuEntry {
            let musicID = associatedChuSong?.musicID ?? entry.musicId
            return ChunithmDataGrabber.getSongCoverUrl(musicId: String(musicID))
        }
        return URL(string: "http://127.0.0.1")!
    }

    private var title: String {
        if let entry = maiEntry {
            return associatedMaiSong?.title ?? "曲目 #\(entry.musicId)"
        }
        if let entry = chuEntry {
            return associatedChuSong?.title ?? "曲目 #\(entry.musicId)"
        }
        return ""
    }

    private var artist: String {
        associatedMaiSong?.basicInfo.artist ?? associatedChuSong?.artist ?? ""
    }

    private var difficultyOption: SongDifficultyOption? {
        if let entry = maiEntry {
            if let song = associatedMaiSong {
                var enriched = entry
                if enriched.associatedSong == nil {
                    enriched.associatedSong = song
                }
                return RecentPlayLogic.maimaiDifficultyOption(for: enriched)
            }
            return RecentPlayLogic.maimaiDifficultyOption(for: entry)
        }
        if let entry = chuEntry {
            if let song = associatedChuSong {
                var enriched = entry
                if enriched.associatedSong == nil {
                    enriched.associatedSong = song
                }
                return RecentPlayLogic.chunithmDifficultyOption(for: enriched)
            }
            return RecentPlayLogic.chunithmDifficultyOption(for: entry)
        }
        return nil
    }

    private var chartTypeTag: (text: String, isDX: Bool)? {
        guard let entry = maiEntry else { return nil }
        return RecentPlayLogic.maimaiChartTypeTag(for: entry.type)
    }

    private var playTimeText: String {
        let timestamp = maiEntry?.timestamp ?? chuEntry?.timestamp ?? 0
        return SongDetailLogic.relativeTimeText(from: timestamp)
    }

    private var scoreText: String {
        if let entry = maiEntry {
            return SongDetailLogic.formatMaimaiScore(entry.achievements)
        }
        if let entry = chuEntry {
            return SongDetailLogic.formatChunithmScore(entry.score)
        }
        return ""
    }

    private var isNewRecord: Bool {
        maiEntry?.newRecord ?? chuEntry?.newRecord ?? false
    }

    private var gradeText: String {
        if let entry = maiEntry {
            return entry.rateString.displayRate
        }
        if let entry = chuEntry {
            return entry.grade.displayRate
        }
        return ""
    }

    private var judgeBadgeText: String? {
        if let entry = maiEntry {
            return SongDetailLogic.maimaiJudgeBadgeText(from: entry.judgeStatus)
        }
        if let entry = chuEntry {
            return SongDetailLogic.chunithmJudgeBadgeText(from: entry.judgeStatus)
        }
        return nil
    }

    private var syncBadgeText: String? {
        if let entry = maiEntry {
            return SongDetailLogic.maimaiSyncBadgeText(from: entry.syncStatus)
        }
        if let entry = chuEntry {
            return SongDetailLogic.chunithmChainBadgeText(from: entry.chainStatus)
        }
        return nil
    }

    private var clearBadgeText: String? {
        guard let entry = chuEntry else { return nil }
        return SongDetailLogic.chunithmClearBadgeText(from: entry.clearStatus)
    }

    private var maimaiJudgeSummary: MaimaiRecentJudgeSummary? {
        guard let entry = maiEntry else { return nil }
        let chart = associatedMaiSong?.charts[orNil: entry.levelIndex]
        return MaimaiRecentJudgeSummary(entry: entry, chart: chart)
    }

    private var maimaiSyncSummary: MaimaiSyncCompanionSummary? {
        guard let entry = maiEntry else { return nil }
        return MaimaiSyncCompanionSummary(entry: entry)
    }

    private var chunithmJudgeSummary: ChunithmRecentJudgeSummary? {
        guard let entry = chuEntry else { return nil }
        return ChunithmRecentJudgeSummary(entry: entry)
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
            if let song = associatedMaiSong, let entry = maiEntry {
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
            guard hasEntry else { return }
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
                Button(action: saveCoverToPhotos) {
                    Label("保存到相册", systemImage: "square.and.arrow.down")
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

                if let maiSong = associatedMaiSong, let entry = maiEntry {
                    NavigationLink {
                        SongDetailView(user: user, maiSong: maiSong, initialLevelIndex: entry.levelIndex)
                    } label: {
                        songDetailRowLabel
                    }
                    .buttonStyle(.plain)
                } else if let chuSong = associatedChuSong, let entry = chuEntry {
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
        guard let song = associatedMaiSong else { return }
        if let availability = try? await Self.previewResourceStore.fetchAvailability() {
            guard !Task.isCancelled else { return }
            availablePreviewLevels = availability.levels(musicId: song.musicId) ?? []
        }
    }

    private func handleChartPreviewTap() {
        if isMaimai {
            if maimaiPreviewUnavailableForEntry {
                showingUnavailablePreviewAlert = true
            } else if associatedMaiSong != nil {
                showingMaimaiPreview = true
            }
            return
        }

        guard let song = associatedChuSong, let entry = chuEntry else { return }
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
            if resolvedImage == nil {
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
            if coverLoader.image == nil || coverLoader.palette == nil {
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
