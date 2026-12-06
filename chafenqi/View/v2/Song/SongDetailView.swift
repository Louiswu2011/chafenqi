//
//  SongDetailView.swift
//  chafenqi
//

import SwiftUI
import AlertToast

private enum SongDisplayMode: Equatable {
    case overview
    case stats(SongStatsTab)

    var isStats: Bool {
        if case .stats = self { return true }
        return false
    }
}

struct SongDetailView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ObservedObject var user: CFQNUser
    @ObservedObject private var alertToast = AlertToastModel.shared

    let maiSong: MaimaiSongData?
    let chuSong: ChunithmMusicData?
    let initialLevelIndex: Int?

    @State private var currentMaiSong: MaimaiSongData?
    @State private var displayMode: SongDisplayMode = .overview
    @State private var selectedLevelIndex: Int
    @State private var activeStatsTab: SongStatsTab = .leaderboard

    @StateObject private var coverLoader = CoverArtworkLoader()
    @Namespace private var heroNamespace

    @State private var showInlineTitle = false
    @State private var isSyncingFav = false
    @State private var loved = false

    // Maimai preview state
    @State private var availablePreviewLevels: [Int]?
    @State private var showingMaimaiPreview = false
    @State private var showingUnavailablePreviewAlert = false
    #if DEBUG
    @State private var showingDevServerSheet = false
    #endif

    // Chunithm preview state
    private let grabber = ChartImageGrabber()
    @State private var availableChuChartDiffs: [Int]?
    @State private var isLoadingChuChart = false
    @State private var chuChartImage: UIImage?
    @State private var showingChuChart = false

    // Comments state
    @State private var comments: [UserComment] = []
    @State private var isLoadingComments = false
    @State private var showingCommentComposer = false

    private static let previewResourceStore = MaimaiPreviewResourceStore()

    init(
        user: CFQNUser,
        maiSong: MaimaiSongData? = nil,
        chuSong: ChunithmMusicData? = nil,
        initialLevelIndex: Int? = nil
    ) {
        self.user = user
        self.maiSong = maiSong
        self.chuSong = chuSong
        self.initialLevelIndex = initialLevelIndex

        _currentMaiSong = State(initialValue: maiSong)
        let resolvedInitial = Self.resolveInitialLevelIndex(
            user: user,
            maiSong: maiSong,
            chuSong: chuSong,
            requested: initialLevelIndex
        )
        _selectedLevelIndex = State(initialValue: resolvedInitial)
    }

    // MARK: - Derived Song Properties

    private var activeMaiSong: MaimaiSongData? {
        currentMaiSong ?? maiSong
    }

    private var isMaimai: Bool {
        activeMaiSong != nil
    }

    private var theme: SongGameTheme {
        SongGameTheme(isMaimai: isMaimai)
    }

    private var songIdentity: String {
        if let song = activeMaiSong {
            return "mai-\(song.musicId)-\(song.type)"
        }
        if let song = chuSong {
            return "chu-\(song.musicID)"
        }
        return "empty"
    }

    private var title: String {
        activeMaiSong?.title ?? chuSong?.title ?? ""
    }

    private var artist: String {
        activeMaiSong?.basicInfo.artist ?? chuSong?.artist ?? ""
    }

    private var bpm: Int {
        activeMaiSong?.basicInfo.bpm ?? chuSong?.bpm ?? 0
    }

    private var genre: String {
        if let song = activeMaiSong {
            return user.data.maimai.genreList.first { $0.genre == song.basicInfo.genre }?.title
                ?? song.basicInfo.genre
        }
        return chuSong?.genre ?? ""
    }

    private var versionText: String {
        if let song = activeMaiSong {
            return user.data.maimai.versionList.first {
                $0.version / 100 == song.basicInfo.version / 100
            }?.title ?? ""
        }
        return chuSong?.from ?? ""
    }

    private var coverURL: URL {
        if let song = activeMaiSong {
            return MaimaiDataGrabber.getSongCoverUrl(coverId: song.coverId)
        }
        if let song = chuSong {
            return ChunithmDataGrabber.getSongCoverUrl(musicId: String(song.musicID))
        }
        return URL(string: "http://127.0.0.1")!
    }

    private var difficultyOptions: [SongDifficultyOption] {
        if let song = activeMaiSong {
            return SongDifficultyOption.maimaiOptions(for: song)
        }
        if let song = chuSong {
            return SongDifficultyOption.chunithmOptions(for: song)
        }
        return []
    }

    private var currentOption: SongDifficultyOption? {
        difficultyOptions.first(where: { $0.levelIndex == selectedLevelIndex }) ?? difficultyOptions.first
    }

    private var shadowColor: Color {
        coverLoader.palette?.shadowColor(for: colorScheme) ?? theme.primaryColor(for: colorScheme)
    }

    private var siblingMaiSong: MaimaiSongData? {
        guard let song = activeMaiSong else { return nil }
        return SongDetailLogic.siblingMaimaiSong(for: song, in: user.data.maimai.songlist)
    }

    private var currentMaiBestEntry: UserMaimaiBestScoreEntry? {
        guard let song = activeMaiSong else { return nil }
        return user.maimai.best.first {
            $0.associatedSong?.musicId == song.musicId && $0.levelIndex == selectedLevelIndex
        }
    }

    private var currentChuBestEntry: UserChunithmBestScoreEntry? {
        guard let song = chuSong else { return nil }
        return user.chunithm.best.first {
            $0.associatedSong?.musicID == song.musicID && $0.levelIndex == selectedLevelIndex
        }
    }

    private var currentMaiRecentEntries: UserMaimaiRecentScores {
        guard let song = activeMaiSong else { return [] }
        return user.maimai.recent.filter {
            $0.associatedSong?.musicId == song.musicId && $0.levelIndex == selectedLevelIndex
        }
    }

    private var currentChuRecentEntries: UserChunithmRecentScores {
        guard let song = chuSong else { return [] }
        return user.chunithm.recent.filter {
            $0.associatedSong?.musicID == song.musicID && $0.levelIndex == selectedLevelIndex
        }
    }

    private var commentMusicId: Int {
        activeMaiSong?.musicId ?? chuSong?.musicID ?? 0
    }

    private var commentMusicFrom: Int {
        isMaimai ? 1 : 0
    }

    private var transitionAnimation: Animation {
        reduceMotion
            ? .easeInOut(duration: 0.2)
            : .spring(response: 0.42, dampingFraction: 0.86)
    }

    // MARK: - Body

    var body: some View {
        ZStack(alignment: .top) {
            Color(.systemGroupedBackground)
                .ignoresSafeArea()

            CoverAmbientHeaderBackground(
                ambientImage: coverLoader.ambientImage,
                palette: coverLoader.palette,
                theme: theme,
                height: displayMode.isStats ? 240 : 420
            )
            .animation(transitionAnimation, value: displayMode.isStats)

            if !displayMode.isStats {
                overviewContent
                    .transition(.identity)
            } else {
                SongStatsWorkspaceView(
                    user: user,
                    maiSong: activeMaiSong,
                    chuSong: chuSong,
                    difficultyOptions: difficultyOptions,
                    selectedLevelIndex: $selectedLevelIndex,
                    activeTab: $activeStatsTab,
                    coverImage: coverLoader.image,
                    coverURL: coverURL,
                    shadowColor: shadowColor,
                    heroNamespace: heroNamespace,
                    reduceMotion: reduceMotion,
                    fallbackChuRecord: currentChuRecentEntries.sorted { $0.timestamp > $1.timestamp }.first,
                    onCopyTitle: copyTitle,
                    onSaveCover: saveCoverToPhotos
                )
                .transition(.identity)
                .simultaneousGesture(leftEdgeBackGesture)
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(displayMode.isStats)
        .toolbarBackground(
            !displayMode.isStats && showInlineTitle ? .visible : .hidden,
            for: .navigationBar
        )
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbar {
            if displayMode.isStats {
                ToolbarItem(placement: .topBarLeading) {
                    HeroToolbarCircleButton(
                        systemName: "chevron.left",
                        accessibilityLabel: "返回歌曲详情",
                        action: returnToOverview
                    )
                }

                ToolbarItem(placement: .principal) {
                    Text(activeStatsTab.title)
                        .font(.headline)
                }

                ToolbarItem(placement: .topBarTrailing) {
                    statsDifficultyMenu
                }
            } else {
                ToolbarItem(placement: .principal) {
                    inlineNavTitle
                }

                ToolbarItemGroup(placement: .topBarTrailing) {
                    HeroToolbarCircleButton(
                        systemName: loved ? "heart.fill" : "heart",
                        tint: loved ? .red : .primary,
                        isLoading: isSyncingFav,
                        bounceTrigger: loved,
                        accessibilityLabel: loved ? "取消收藏" : "收藏曲目"
                    ) {
                        Task {
                            await toggleLoved(targetState: !loved)
                        }
                    }
                    .disabled(isSyncingFav)
                    .sensoryFeedback(.impact(weight: .light), trigger: loved)
                    #if DEBUG
                    .accessibilityIdentifier("songDetail.favorite")
                    #endif

                    overviewMoreMenu
                }
            }
        }
        .toast(isPresenting: $alertToast.show) {
            alertToast.toast
        }
        .fullScreenCover(isPresented: $showingMaimaiPreview) {
            if let song = activeMaiSong {
                MaimaiChartPreviewView(
                    params: MaimaiChartPreviewParams(
                        musicId: song.musicId,
                        type: song.type,
                        levelIndex: selectedLevelIndex,
                        debug: isDebugBuild,
                        remote: true,
                        title: song.title
                    )
                )
            }
        }
        .sheet(isPresented: $showingChuChart) {
            if let chuChartImage {
                SongChartPreviewSheet(
                    chartImage: chuChartImage,
                    title: "\(title) · \(currentOption?.fullName ?? "")"
                )
            }
        }
        .sheet(isPresented: $showingCommentComposer) {
            CommentComposerView(
                user: user,
                musicId: commentMusicId,
                musicFrom: commentMusicFrom,
                showingComposer: $showingCommentComposer
            )
        }
        #if DEBUG
        .sheet(isPresented: $showingDevServerSheet) {
            ChartPlayerDevServerSheet()
        }
        #endif
        .alert("该难度暂无动态预览", isPresented: $showingUnavailablePreviewAlert) {
            Button("在 Bilibili 搜索谱面确认") {
                openBilibiliSearch(for: selectedLevelIndex)
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("服务器暂未收录该难度的动态谱面，是否前往 Bilibili 搜索谱面确认？")
        }
        .onChange(of: showingCommentComposer) { _, isPresented in
            if !isPresented {
                Task { await loadComments() }
            }
        }
        .task(id: songIdentity) {
            await loadSongResources()
        }
        .task(id: coverURL) {
            await coverLoader.load(url: coverURL)
        }
        .analyticsScreen(
            name: "song_detail_screen",
            extraParameters: ["musicTitle": title, "mode": isMaimai ? 0 : 1]
        )
    }

    // MARK: - Overview Content

    private var overviewContent: some View {
        ScrollView {
            VStack(spacing: 16) {
                heroSection
                myScoreCard
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                historyPreviewCard
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                commentsCard
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 32)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
        .coordinateSpace(name: "songDetailScroll")
    }

    private var heroSection: some View {
        VStack(spacing: 0) {
            SongArtworkView(
                image: coverLoader.image,
                cornerRadius: 24,
                shadowColor: shadowColor,
                isCompact: false
            )
            .heroMatched("cover", in: heroNamespace, properties: .frame, enabled: !reduceMotion)
            .frame(width: 184, height: 184)
            .zIndex(10)
            .contextMenu {
                Button(action: saveCoverToPhotos) {
                    Label("保存到相册", systemImage: "square.and.arrow.down")
                }
            }

            Text(title)
                .font(.title2.bold())
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .padding(.top, 14)
                .heroMatched("title", in: heroNamespace, properties: .position, enabled: !reduceMotion)
                .background(
                    GeometryReader { proxy in
                        let passed = proxy.frame(in: .named("songDetailScroll")).maxY < 24
                        Color.clear
                            .onAppear {
                                if showInlineTitle != passed {
                                    showInlineTitle = passed
                                }
                            }
                            .onChange(of: passed) { _, newValue in
                                withAnimation(.easeInOut(duration: 0.18)) {
                                    showInlineTitle = newValue
                                }
                            }
                    }
                )
                .contextMenu {
                    Button(action: copyTitle) {
                        Label("复制曲名", systemImage: "doc.on.doc")
                    }
                }

            Text(artist)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .padding(.top, 3)
                .heroMatched("artist", in: heroNamespace, properties: .position, enabled: !reduceMotion)

            metaCapsulesRow
                .padding(.top, 10)
                .transition(.opacity)

            if !difficultyOptions.isEmpty {
                DifficultyStripView(
                    options: difficultyOptions,
                    selectedLevelIndex: $selectedLevelIndex,
                    theme: theme,
                    heroNamespace: heroNamespace,
                    reduceMotion: reduceMotion
                )
                .padding(.top, 14)
            }

            heroActionRow
                .padding(.top, 12)
                .transition(.opacity)
        }
    }

    private var metaCapsulesRow: some View {
        ViewThatFits(in: .horizontal) {
            metaCapsulesContent
            ScrollView(.horizontal, showsIndicators: false) {
                metaCapsulesContent
                    .padding(.horizontal, 4)
            }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        }
    }

    private var metaCapsulesContent: some View {
        HStack(spacing: 6) {
            if bpm > 0 {
                SongMetaCapsule(text: "BPM \(bpm)", monospaced: true)
            }
            if !genre.isEmpty {
                SongMetaCapsule(text: genre)
            }
            if !versionText.isEmpty {
                SongMetaCapsule(text: versionText)
            }
            if let song = activeMaiSong {
                SongMetaCapsule(
                    text: song.type == "DX" ? "DX" : "标准",
                    isAccent: song.type == "DX",
                    theme: .maimai
                )
            }
        }
    }

    private var heroActionRow: some View {
        let primaryShape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        let primaryBg = theme.primaryColor(for: colorScheme)
        let primaryFg = theme.primaryButtonForegroundColor(for: colorScheme)

        return HStack(spacing: 12) {
            Button(action: handleChartPreviewTap) {
                HStack(spacing: 8) {
                    if isLoadingChuChart {
                        ProgressView()
                            .tint(primaryFg)
                    } else {
                        Image(systemName: isMaimai ? "play.fill" : "rectangle.expand.vertical")
                            .font(.subheadline.weight(.semibold))
                    }
                    Text(maimaiPreviewUnavailableForSelection ? "暂无预览" : "谱面预览")
                        .font(.subheadline.weight(.semibold))
                }
                .foregroundStyle(primaryFg)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(
                    primaryShape
                        .fill(primaryBg)
                        .opacity(maimaiPreviewUnavailableForSelection ? 0.72 : 1.0)
                )
                .shadow(color: primaryBg.opacity(0.28), radius: 10, y: 5)
            }
            .buttonStyle(.plain)
            .disabled(isLoadingChuChart)
            .accessibilityLabel(Text(previewAccessibilityLabel))
            #if DEBUG
            .accessibilityIdentifier("songDetail.expandChart")
            #endif

            Button {
                enterStats(tab: .leaderboard)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chart.bar.xaxis")
                        .font(.subheadline.weight(.semibold))
                    Text("排行与分析")
                        .font(.subheadline.weight(.semibold))
                }
                .foregroundStyle(theme.primaryColor(for: colorScheme))
                .padding(.horizontal, 14)
                .frame(minWidth: 132)
                .frame(height: 50)
                .background {
                    primaryShape
                        .fill(.ultraThinMaterial)
                        .overlay {
                            if colorScheme == .light {
                                primaryShape.fill(Color.white.opacity(0.45))
                            }
                        }
                        .overlay(
                            primaryShape.strokeBorder(
                                colorScheme == .dark
                                    ? Color.white.opacity(0.14)
                                    : Color.black.opacity(0.06),
                                lineWidth: 0.5
                            )
                        )
                }
            }
            .buttonStyle(.plain)
            #if DEBUG
            .accessibilityIdentifier("songDetail.stats.\(selectedLevelIndex)")
            #endif
        }
    }

    // MARK: - My Score Card

    private var myScoreCard: some View {
        let charter = currentOption?.charter ?? ""
        let charterLabel = charter.isEmpty ? "-" : charter

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text("我的成绩")
                    .font(.headline)
                Spacer()
                if let currentOption {
                    Text("定数 \(currentOption.displayValue)")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                    SongDifficultyPill(option: currentOption, theme: theme, showConstant: false)
                }
            }

            if let maiEntry = currentMaiBestEntry {
                maimaiScoreCardBody(entry: maiEntry, charter: charterLabel)
            } else if let chuEntry = currentChuBestEntry {
                chunithmScoreCardBody(entry: chuEntry, charter: charterLabel)
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "music.note")
                        .font(.title2)
                        .foregroundStyle(.tertiary)
                    Text("尚未游玩该难度")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)

                Divider()

                HStack {
                    Spacer()
                    Text("谱师 \(charterLabel)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
        .animation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.88), value: selectedLevelIndex)
    }

    @ViewBuilder
    private func maimaiScoreCardBody(entry: UserMaimaiBestScoreEntry, charter: String) -> some View {
        let judgeBadge = SongDetailLogic.maimaiJudgeBadgeText(from: entry.judgeStatus)
        let syncBadge = SongDetailLogic.maimaiSyncBadgeText(from: entry.syncStatus)
        let notes = activeMaiSong.map {
            SongDifficultyOption.maimaiChartInfo(for: $0, levelIndex: selectedLevelIndex).notes
        } ?? []
        let dxSummary = MaimaiDXScoreSummary(dxScore: entry.dxScore, notes: notes)

        Text(SongDetailLogic.formatMaimaiScore(entry.achievements))
            .font(.system(.largeTitle, design: .rounded).weight(.bold))
            .monospacedDigit()
            .contentTransition(.numericText())

        HStack(spacing: 6) {
            SongGradeBadge(grade: entry.rateString)
            if let judgeBadge {
                SongStatusBadge(text: judgeBadge, style: .judge)
            }
            if let syncBadge {
                SongStatusBadge(text: syncBadge, style: .sync)
            }
            Spacer(minLength: 8)
            Text("单曲 Rating \(entry.rating)")
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(.secondary)
                .contentTransition(.numericText())
        }

        Divider()

        HStack(spacing: 10) {
            if let dxSummary {
                HStack(spacing: 6) {
                    Text("DX分数 \(dxSummary.score) / \(dxSummary.maxScore)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    if dxSummary.stars > 0 {
                        HStack(spacing: 1.5) {
                            ForEach(0..<5, id: \.self) { starIndex in
                                Image(systemName: starIndex < dxSummary.stars ? "star.fill" : "star")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(
                                        starIndex < dxSummary.stars
                                            ? SongRGBColor(hex: colorScheme == .dark ? 0xFFD147 : 0xF5A623).swiftUIColor
                                            : Color.secondary.opacity(0.35)
                                    )
                            }
                        }
                        .accessibilityLabel("\(dxSummary.stars) 星")
                    }
                }
            } else if entry.dxScore > 0 {
                Text("DX分数 \(entry.dxScore)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            Text("谱师 \(charter)")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    @ViewBuilder
    private func chunithmScoreCardBody(entry: UserChunithmBestScoreEntry, charter: String) -> some View {
        let clearBadge = SongDetailLogic.chunithmClearBadgeText(from: entry.clearStatus)
        let judgeBadge = SongDetailLogic.chunithmJudgeBadgeText(from: entry.judgeStatus)
        let chainBadge = SongDetailLogic.chunithmChainBadgeText(from: entry.chainStatus)

        Text(SongDetailLogic.formatChunithmScore(entry.score))
            .font(.system(.largeTitle, design: .rounded).weight(.bold))
            .monospacedDigit()
            .contentTransition(.numericText())

        HStack(spacing: 6) {
            SongGradeBadge(grade: entry.grade)
            if let clearBadge {
                SongStatusBadge(text: clearBadge, style: .clear)
            }
            if let judgeBadge {
                SongStatusBadge(text: judgeBadge, style: .judge)
            }
            if let chainBadge {
                SongStatusBadge(text: chainBadge, style: .sync)
            }
            Spacer(minLength: 8)
            Text("单曲 Rating \(String(format: "%.2f", entry.rating))")
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(.secondary)
                .contentTransition(.numericText())
        }

        Divider()

        HStack(spacing: 10) {
            Text("谱师 \(charter)")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Spacer(minLength: 8)

            if entry.lastModified > 0 {
                Text("更新于 \(SongDetailLogic.relativeTimeText(from: entry.lastModified))")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - History Preview Card

    private var historyPreviewCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("游玩记录")
                    .font(.headline)
                Spacer()
                Button {
                    enterStats(tab: .history)
                } label: {
                    HStack(spacing: 3) {
                        Text("查看全部")
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(theme.primaryColor(for: colorScheme))
                }
                .buttonStyle(.plain)
            }

            if !user.isPremium {
                HStack(spacing: 12) {
                    Image(systemName: "lock.fill")
                        .font(.title3)
                        .foregroundStyle(theme.primaryColor(for: colorScheme))

                    Text("订阅会员解锁单曲成绩趋势与完整历史记录")
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    Spacer(minLength: 6)

                    NavigationLink {
                        NotPremiumView()
                    } label: {
                        Text("了解会员")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(theme.primaryColor(for: colorScheme))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(theme.softTintColor(for: colorScheme)))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.vertical, 4)
            } else if isMaimai {
                let summary = SongHistorySummary.maimai(currentMaiRecentEntries)
                if summary.playCount == 0 {
                    emptyHistoryInlineView
                } else {
                    SongScoreTrendChartView(
                        points: summary.trendPoints,
                        theme: theme,
                        isMaimai: true,
                        interactive: false
                    )
                    Divider()
                    ForEach(Array(summary.recentPreview.enumerated()), id: \.offset) { index, record in
                        NavigationLink {
                            RecentDetail(user: user, maiEntry: record, hideSongInfo: true)
                        } label: {
                            HStack(spacing: 8) {
                                Text(SongDetailLogic.relativeTimeText(from: record.timestamp))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                SongGradeBadge(grade: record.rateString)
                                Spacer()
                                Text(SongDetailLogic.formatMaimaiScore(record.achievements))
                                    .font(.subheadline.weight(.semibold).monospacedDigit())
                                Image(systemName: "chevron.right")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(.vertical, 6)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if index < summary.recentPreview.count - 1 {
                            Divider()
                        }
                    }
                }
            } else {
                let summary = SongHistorySummary.chunithm(currentChuRecentEntries)
                if summary.playCount == 0 {
                    emptyHistoryInlineView
                } else {
                    SongScoreTrendChartView(
                        points: summary.trendPoints,
                        theme: theme,
                        isMaimai: false,
                        interactive: false
                    )
                    Divider()
                    ForEach(Array(summary.recentPreview.enumerated()), id: \.offset) { index, record in
                        NavigationLink {
                            RecentDetail(user: user, chuEntry: record, hideSongInfo: true)
                        } label: {
                            HStack(spacing: 8) {
                                Text(SongDetailLogic.relativeTimeText(from: record.timestamp))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                SongGradeBadge(grade: record.grade)
                                Spacer()
                                Text(SongDetailLogic.formatChunithmScore(record.score))
                                    .font(.subheadline.weight(.semibold).monospacedDigit())
                                Image(systemName: "chevron.right")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(.vertical, 6)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if index < summary.recentPreview.count - 1 {
                            Divider()
                        }
                    }
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    private var emptyHistoryInlineView: some View {
        HStack(spacing: 10) {
            Image(systemName: "clock.arrow.circlepath")
                .foregroundStyle(.tertiary)
            Text("暂无该难度近期游玩记录")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 8)
    }

    // MARK: - Comments Card

    private var commentsCard: some View {
        let latestComments = Array(comments.sorted { $0.timestamp > $1.timestamp }.prefix(2))

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(comments.isEmpty ? "评论" : "评论 (\(comments.count))")
                    .font(.headline)
                Spacer()
                NavigationLink {
                    CommentDetail(
                        user: user,
                        musicId: commentMusicId,
                        musicFrom: commentMusicFrom,
                        comments: comments
                    )
                } label: {
                    HStack(spacing: 3) {
                        Text("查看全部")
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(theme.primaryColor(for: colorScheme))
                }
                .buttonStyle(.plain)
            }

            if isLoadingComments && comments.isEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            } else if latestComments.isEmpty {
                Text("暂无评论，来写下第一条谱面心得吧")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 4)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(latestComments.enumerated()), id: \.element.id) { index, comment in
                        HStack(alignment: .top, spacing: 10) {
                            Text(String(comment.username.prefix(1)).uppercased())
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.secondary)
                                .frame(width: 32, height: 32)
                                .background(Circle().fill(Color(.tertiarySystemFill)))

                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(comment.username)
                                        .font(.subheadline.weight(.semibold))
                                        .lineLimit(1)
                                    Spacer()
                                    Text(comment.dateString)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Text(comment.content)
                                    .font(.subheadline)
                                    .foregroundStyle(.primary)
                                    .lineLimit(3)
                                    .multilineTextAlignment(.leading)
                            }
                        }
                        .padding(.vertical, 8)

                        if index < latestComments.count - 1 {
                            Divider()
                        }
                    }
                }
            }

            Button {
                showingCommentComposer = true
            } label: {
                Label("写评论", systemImage: "square.and.pencil")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.primaryColor(for: colorScheme))
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color(.tertiarySystemFill))
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    // MARK: - Navigation Chrome Helpers

    private var inlineNavTitle: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(theme.difficultyColor(for: selectedLevelIndex))
                .frame(width: 8, height: 8)
            Text(title)
                .font(.headline)
                .lineLimit(1)
        }
        .opacity(showInlineTitle ? 1 : 0)
        .allowsHitTesting(false)
    }

    private var overviewMoreMenu: some View {
        Menu {
            Button(action: copyTitle) {
                Label("复制曲名", systemImage: "doc.on.doc")
            }

            Button(action: saveCoverToPhotos) {
                Label("保存封面到相册", systemImage: "square.and.arrow.down")
            }

            Button {
                openBilibiliSearch(for: selectedLevelIndex)
            } label: {
                Label("在 Bilibili 搜索谱面确认", systemImage: "magnifyingglass")
            }

            if difficultyOptions.count > 1 {
                Menu {
                    ForEach(difficultyOptions) { option in
                        Button("\(option.fullName) \(option.displayValue)") {
                            openBilibiliSearch(for: option.levelIndex)
                        }
                    }
                } label: {
                    Label("搜索其他难度谱面确认", systemImage: "list.bullet")
                }
            }

            if let sibling = siblingMaiSong {
                Divider()
                Button {
                    switchToMaimaiSong(sibling)
                } label: {
                    Label(
                        "切换至\(sibling.type == "DX" ? "DX" : "标准")谱面",
                        systemImage: "arrow.left.arrow.right"
                    )
                }
            }

            #if DEBUG
            if isMaimai {
                Divider()
                Button {
                    showingDevServerSheet = true
                } label: {
                    Label("播放器开发服务器设置", systemImage: "wrench.and.screwdriver")
                }
            }
            #endif
        } label: {
            HeroToolbarCircleLabel(systemName: "ellipsis")
        }
        .accessibilityLabel(Text("更多操作"))
    }

    private var statsDifficultyMenu: some View {
        Menu {
            ForEach(difficultyOptions) { option in
                Button {
                    withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : .spring(response: 0.28, dampingFraction: 0.85)) {
                        selectedLevelIndex = option.levelIndex
                    }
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
        .accessibilityLabel(Text("切换难度"))
        #if DEBUG
        .accessibilityIdentifier("songDetail.chartDifficulty")
        #endif
    }

    private var leftEdgeBackGesture: some Gesture {
        DragGesture(minimumDistance: 14, coordinateSpace: .local)
            .onEnded { value in
                guard value.startLocation.x <= 44,
                      value.translation.width > 56,
                      abs(value.translation.height) < 70 else {
                    return
                }
                returnToOverview()
            }
    }

    // MARK: - Actions & Networking

    private var isDebugBuild: Bool {
        #if DEBUG
        true
        #else
        false
        #endif
    }

    private var maimaiPreviewUnavailableForSelection: Bool {
        guard isMaimai, let availablePreviewLevels else { return false }
        return !availablePreviewLevels.contains(selectedLevelIndex)
    }

    private var previewAccessibilityLabel: String {
        if let option = currentOption {
            return "预览 \(option.fullName) 谱面"
        }
        return "谱面预览"
    }

    private func enterStats(tab: SongStatsTab) {
        activeStatsTab = tab
        withAnimation(transitionAnimation) {
            displayMode = .stats(tab)
        }
    }

    private func returnToOverview() {
        withAnimation(transitionAnimation) {
            displayMode = .overview
        }
    }

    private func switchToMaimaiSong(_ sibling: MaimaiSongData) {
        withAnimation(reduceMotion ? .easeInOut(duration: 0.18) : .spring(response: 0.3, dampingFraction: 0.86)) {
            currentMaiSong = sibling
            selectedLevelIndex = Self.resolveInitialLevelIndex(
                user: user,
                maiSong: sibling,
                chuSong: nil,
                requested: nil
            )
        }
    }

    private func handleChartPreviewTap() {
        if isMaimai {
            if maimaiPreviewUnavailableForSelection {
                showingUnavailablePreviewAlert = true
            } else {
                showingMaimaiPreview = true
            }
            return
        }

        guard let song = chuSong else { return }
        if let available = availableChuChartDiffs, !available.contains(selectedLevelIndex) {
            alertToast.toast = AlertToast(
                displayMode: .hud,
                type: .error(.red),
                title: "暂无该难度谱面图"
            )
            return
        }

        Task {
            isLoadingChuChart = true
            defer { isLoadingChuChart = false }
            do {
                let image = try await grabber.downloadChartImage(
                    musicId: String(song.musicID),
                    diffIndex: selectedLevelIndex
                )
                guard !Task.isCancelled else { return }
                chuChartImage = image
                showingChuChart = true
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

    private func openBilibiliSearch(for levelIndex: Int) {
        let label = difficultyOptions.first(where: { $0.levelIndex == levelIndex })?.fullName
            ?? (isMaimai ? maimaiLevelLabel[levelIndex] : chunithmLevelLabel[levelIndex])
            ?? ""
        guard let url = SongDetailLogic.bilibiliSearchURL(
            title: title,
            difficultyLabel: label,
            isMaimai: isMaimai
        ) else {
            return
        }
        openURL(url)
    }

    private func loadSongResources() async {
        availablePreviewLevels = nil
        availableChuChartDiffs = nil
        updateLovedState()
        ensureValidSelectedDifficulty()

        async let commentsTask: Void = loadComments()
        if let song = activeMaiSong {
            async let availabilityTask: Void = loadMaimaiAvailability(musicId: song.musicId)
            _ = await (commentsTask, availabilityTask)
        } else if let song = chuSong {
            async let chuDiffsTask: Void = loadChunithmAvailableChartDiffs(musicId: song.musicID)
            _ = await (commentsTask, chuDiffsTask)
        } else {
            await commentsTask
        }
    }

    private func loadComments() async {
        guard commentMusicId > 0 else { return }
        isLoadingComments = true
        defer { isLoadingComments = false }
        do {
            let loaded = try await CFQCommentServer.loadComments(
                authToken: user.jwtToken,
                mode: commentMusicFrom,
                musicId: commentMusicId
            )
            guard !Task.isCancelled else { return }
            comments = loaded
        } catch {
            print("[SongDetailView] Failed to load comments:", error)
        }
    }

    private func loadMaimaiAvailability(musicId: Int) async {
        if let availability = try? await Self.previewResourceStore.fetchAvailability() {
            guard !Task.isCancelled else { return }
            availablePreviewLevels = availability.levels(musicId: musicId) ?? []
        }
    }

    private func loadChunithmAvailableChartDiffs(musicId: Int) async {
        if let diffs = try? await CFQServer.Chunithm.fetchChartDiffs(musicId: musicId) {
            guard !Task.isCancelled else { return }
            availableChuChartDiffs = diffs
        }
    }

    private func updateLovedState() {
        if let song = activeMaiSong {
            loved = user.remoteOptions.maimaiFavList
                .components(separatedBy: ",")
                .contains(String(song.musicId))
        } else if let song = chuSong {
            loved = user.remoteOptions.chunithmFavList
                .components(separatedBy: ",")
                .contains(String(song.musicID))
        }
    }

    private func ensureValidSelectedDifficulty() {
        let validIndices = Set(difficultyOptions.map(\.levelIndex))
        if !validIndices.isEmpty && !validIndices.contains(selectedLevelIndex) {
            selectedLevelIndex = Self.resolveInitialLevelIndex(
                user: user,
                maiSong: activeMaiSong,
                chuSong: chuSong,
                requested: initialLevelIndex
            )
        }
    }

    private func toggleLoved(targetState: Bool) async {
        guard !isSyncingFav else { return }
        isSyncingFav = true
        defer { isSyncingFav = false }

        let previous = loved
        loved = targetState

        let updatedString: String?
        if let song = activeMaiSong {
            if targetState {
                updatedString = await CFQUserServer.addFavMusic(
                    authToken: user.jwtToken,
                    game: 1,
                    musicId: String(song.musicId)
                )
            } else {
                updatedString = await CFQUserServer.removeFavMusic(
                    authToken: user.jwtToken,
                    game: 1,
                    musicId: String(song.musicId)
                )
            }
            if let updatedString {
                user.remoteOptions.maimaiFavList = updatedString
            } else {
                loved = previous
                alertToast.toast = AlertToast(displayMode: .hud, type: .error(.red), title: "收藏操作失败")
            }
        } else if let song = chuSong {
            if targetState {
                updatedString = await CFQUserServer.addFavMusic(
                    authToken: user.jwtToken,
                    game: 0,
                    musicId: String(song.musicID)
                )
            } else {
                updatedString = await CFQUserServer.removeFavMusic(
                    authToken: user.jwtToken,
                    game: 0,
                    musicId: String(song.musicID)
                )
            }
            if let updatedString {
                user.remoteOptions.chunithmFavList = updatedString
            } else {
                loved = previous
                alertToast.toast = AlertToast(displayMode: .hud, type: .error(.red), title: "收藏操作失败")
            }
        } else {
            loved = previous
        }
    }

    private static func resolveInitialLevelIndex(
        user: CFQNUser,
        maiSong: MaimaiSongData?,
        chuSong: ChunithmMusicData?,
        requested: Int?
    ) -> Int {
        if let song = maiSong {
            let options = SongDifficultyOption.maimaiOptions(for: song)
            if let requested, options.contains(where: { $0.levelIndex == requested }) {
                return requested
            }
            let played = Set(
                user.maimai.best
                    .filter { $0.associatedSong?.musicId == song.musicId }
                    .map(\.levelIndex)
            )
            return SongDetailLogic.defaultSelectedDifficulty(options: options, playedLevelIndices: played) ?? 3
        }

        if let song = chuSong {
            let options = SongDifficultyOption.chunithmOptions(for: song)
            if let requested, options.contains(where: { $0.levelIndex == requested }) {
                return requested
            }
            let played = Set(
                user.chunithm.best
                    .filter { $0.associatedSong?.musicID == song.musicID }
                    .map(\.levelIndex)
            )
            return SongDetailLogic.defaultSelectedDifficulty(options: options, playedLevelIndices: played) ?? 3
        }

        return requested ?? 3
    }
}

// MARK: - Supporting Sheets

private struct SongChartPreviewSheet: View {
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

#if DEBUG
private struct ChartPlayerDevServerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(chartPlayerDevURLKey) private var devURLText = ""

    private var devStatusText: String {
        if let url = normalizeDevServerURL(devURLText) {
            return "当前生效：\(url.absoluteString)"
        }
        return "当前模式：内置播放器"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("播放器开发服务器") {
                    TextField("http://192.168.x.x:5180", text: $devURLText)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)

                    Text(devStatusText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if !devURLText.isEmpty {
                    Section {
                        Button("清除开发服务器地址", role: .destructive) {
                            devURLText = ""
                        }
                    }
                }
            }
            .navigationTitle("播放器调试设置")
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
#endif
