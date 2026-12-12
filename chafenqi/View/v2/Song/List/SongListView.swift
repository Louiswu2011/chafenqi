//
//  SongListView.swift
//  chafenqi
//
//  Redesigned iOS 17 song catalog view with quick filter strip, insetGrouped list,
//  and native filter & sort sheet.
//

import SwiftUI

extension SongListSourceSnapshot {
    @MainActor
    init(user: CFQNUser) {
        self.init(
            chuMusics: user.data.chunithm.musics,
            chuBest: user.chunithm.best,
            maiSongs: user.data.maimai.songlist,
            maiBest: user.maimai.best,
            versionList: user.data.maimai.versionList,
            genreList: user.data.maimai.genreList,
            chuFavList: user.remoteOptions.chunithmFavList,
            maiFavList: user.remoteOptions.maimaiFavList
        )
    }
}

struct SongListView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("songListShowsConstant") private var showsConstant = false
    @ObservedObject var user: CFQNUser

    @State private var showFilterView: Bool = false
    @State private var searchText: String = ""
    /// Search text the visible list was built with (debounced from `searchText`).
    @State private var appliedSearchText: String = ""

    @State private var chuSongList: [ChunithmMusicData] = []
    @State private var maiSongList: [MaimaiSongData] = []
    /// False until the first filtered list has been built, so "no matches" is never shown for "not built yet".
    @State private var hasBuiltList: Bool = false

    @State private var chuBestMap: [Int: [Int: SongListBestSummary]] = [:]
    @State private var maiBestMap: [Int: [Int: SongListBestSummary]] = [:]
    @State private var chuFavIds: Set<String> = []
    @State private var maiFavIds: Set<String> = []
    @State private var maiDuplicateTitles: Set<String> = []
    @State private var maiVersionTitleByIndex: [Int: String] = [:]
    /// Filter contexts, rebuilt only when the underlying data version changes (not per keystroke).
    @State private var chuContext: SongListFilter.ChunithmContext?
    @State private var maiContext: SongListFilter.MaimaiContext?

    @State private var chuOption: SongListFilterOptions = SongListFilterOptions()
    @State private var maiOption: SongListFilterOptions = SongListFilterOptions()
    @State private var lastSource: SongListSourceSnapshot? = nil
    @State private var shuffleSeed: UInt64 = UInt64.random(in: 1...UInt64.max)
    /// Results hidden only because Utage / World's End charts are hidden.
    @State private var hiddenSpecialCount: Int = 0

    @State private var showReloadButton: Bool = false
    @State private var isReloading: Bool = false

    private static let reloadButtonDelay: UInt64 = 6_000_000_000

    private var isMaimai: Bool {
        user.currentMode == 1
    }

    private var theme: SongGameTheme {
        SongGameTheme(isMaimai: isMaimai)
    }

    private var currentOption: SongListFilterOptions {
        isMaimai ? maiOption : chuOption
    }

    private var activeFilterCount: Int {
        SongListLogic.activeFilterCount(option: currentOption, isMaimai: isMaimai)
    }

    private var isFilterOrSearchActive: Bool {
        SongListLogic.isFilterOrSearchActive(
            option: currentOption,
            searchText: appliedSearchText,
            isMaimai: isMaimai
        )
    }

    private var isSourceEmpty: Bool {
        isMaimai ? user.data.maimai.songlist.isEmpty : user.data.chunithm.musics.isEmpty
    }

    private var currentResultCount: Int {
        isMaimai ? maiSongList.count : chuSongList.count
    }

    private var currentSource: SongListSourceSnapshot {
        SongListSourceSnapshot(user: user)
    }

    var body: some View {
        Group {
            if isSourceEmpty {
                libraryLoadingView
            } else {
                List {
                    Section {
                        quickFilterStrip
                            .listRowInsets(EdgeInsets(top: 2, leading: 0, bottom: 2, trailing: 0))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }

                    // One section in every state: only the header content changes, so the list keeps its
                    // identity (and scroll position) while searching, filtering or clearing.
                    Section {
                        songListSectionContent
                    } header: {
                        resultHeader
                    }
                }
                .listStyle(.insetGrouped)
                .listSectionSpacing(8)
            }
        }
        .tint(theme.primaryColor(for: colorScheme))
        .navigationTitle("歌曲列表")
        .navigationBarTitleDisplayMode(.large)
        .searchable(
            text: $searchText,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: Text("搜索曲名、曲师或分类")
        )
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled(true)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showFilterView = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: activeFilterCount > 0
                              ? "line.3.horizontal.decrease.circle.fill"
                              : "line.3.horizontal.decrease.circle")
                        if activeFilterCount > 0 {
                            Text("\(activeFilterCount)")
                                .font(.caption2.weight(.bold).monospacedDigit())
                                .foregroundStyle(theme.primaryButtonForegroundColor(for: colorScheme))
                                .padding(.horizontal, 6)
                                .frame(minWidth: 18, minHeight: 18)
                                .background(Capsule().fill(theme.primaryColor(for: colorScheme)))
                        }
                    }
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(
                    Text(activeFilterCount > 0 ? "筛选与排序，已启用 \(activeFilterCount) 项" : "筛选与排序")
                )
            }
        }
        .sheet(isPresented: $showFilterView) {
            SongListFilterView(
                user: user,
                initialOptions: currentOption,
                matchCountProvider: { previewOption in
                    previewMatchCount(for: previewOption)
                },
                onApply: { applied in
                    applyOptions(applied)
                }
            )
        }
        .analyticsScreen(name: "songlist_screen")
        .onAppear {
            syncWithSourceIfNeeded()
        }
        .onChange(of: currentSource) { _, _ in
            syncWithSourceIfNeeded()
        }
        .onChange(of: user.currentMode) { _, _ in
            refresh()
        }
        .onChange(of: chuOption) { _, _ in
            if !isMaimai {
                refresh()
            }
        }
        .onChange(of: maiOption) { _, _ in
            if isMaimai {
                refresh()
            }
        }
        .task(id: searchText) {
            await debounceSearch(for: searchText)
        }
        .onSubmit(of: .search) {
            applySearchIfNeeded(searchText)
        }
        .task(id: isSourceEmpty) {
            await revealReloadButtonIfStillEmpty()
        }
    }

    // MARK: - Library Loading

    private var libraryLoadingView: some View {
        VStack(spacing: 14) {
            ProgressView()
            Text("正在加载曲库…")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            if showReloadButton {
                Button {
                    reloadLibrary()
                } label: {
                    if isReloading {
                        ProgressView()
                    } else {
                        Text("重新加载")
                    }
                }
                .buttonStyle(.bordered)
                .disabled(isReloading)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
    }

    private func revealReloadButtonIfStillEmpty() async {
        guard isSourceEmpty else {
            showReloadButton = false
            return
        }
        try? await Task.sleep(nanoseconds: Self.reloadButtonDelay)
        guard !Task.isCancelled else { return }
        showReloadButton = isSourceEmpty
    }

    private func reloadLibrary() {
        guard !isReloading else { return }
        isReloading = true
        Task {
            // Existing refresh entry point; failures simply leave the button available for another try.
            try? await user.refresh()
            isReloading = false
        }
    }

    // MARK: - List Content & Header

    @ViewBuilder
    private var songListSectionContent: some View {
        if !hasBuiltList {
            HStack {
                Spacer()
                ProgressView()
                Spacer()
            }
            .frame(minHeight: 200)
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        } else if currentResultCount == 0 {
            emptyResultView
                .frame(maxWidth: .infinity, minHeight: 320)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
        } else if !isMaimai {
            ForEach(chuSongList, id: \.musicID) { entry in
                SongItemView(
                    user: user,
                    chuSong: entry,
                    filterOption: chuOption,
                    bestScoresByDiff: chuBestMap[entry.musicID] ?? [:],
                    isLoved: chuFavIds.contains(String(entry.musicID)),
                    showsConstant: showsConstant
                )
            }
        } else {
            ForEach(maiSongList, id: \.musicId) { entry in
                SongItemView(
                    user: user,
                    maiSong: entry,
                    duplicateTitles: maiDuplicateTitles,
                    filterOption: maiOption,
                    bestScoresByDiff: maiBestMap[entry.musicId] ?? [:],
                    isLoved: maiFavIds.contains(String(entry.musicId)),
                    versionTitle: maiVersionTitleByIndex[entry.basicInfo.version / 100],
                    showsConstant: showsConstant
                )
            }
        }
    }

    private var emptyResultView: some View {
        ContentUnavailableView {
            Label("未找到匹配曲目", systemImage: "magnifyingglass")
        } description: {
            if hiddenSpecialCount > 0 {
                Text("有 \(hiddenSpecialCount) 首\(SongListLogic.specialChartName(isMaimai: isMaimai))谱面被隐藏")
            } else {
                Text("尝试调整关键词或清除部分筛选条件")
            }
        } actions: {
            if hiddenSpecialCount > 0 {
                Button(SongListLogic.showSpecialChartsActionTitle(isMaimai: isMaimai)) {
                    showHiddenSpecialCharts()
                }
                .buttonStyle(.borderedProminent)
                .foregroundStyle(theme.primaryButtonForegroundColor(for: colorScheme))

                Button("清除筛选与搜索") {
                    resetAll()
                }
                .buttonStyle(.bordered)
            } else {
                Button("清除筛选与搜索") {
                    resetAll()
                }
                .buttonStyle(.borderedProminent)
                .foregroundStyle(theme.primaryButtonForegroundColor(for: colorScheme))
            }
        }
    }

    @ViewBuilder
    private var resultHeader: some View {
        if isFilterOrSearchActive && hasBuiltList {
            resultHeaderBar
        }
    }

    private var resultHeaderBar: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("\(currentResultCount) 首")
                    .font(.footnote.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.secondary)
                Spacer()
                Button("重置") {
                    resetAll()
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(theme.primaryColor(for: colorScheme))
            }

            if hiddenSpecialCount > 0 && currentResultCount > 0 {
                HStack(spacing: 4) {
                    Text(SongListLogic.hiddenSpecialHeaderText(count: hiddenSpecialCount, isMaimai: isMaimai))
                        .foregroundStyle(.secondary)
                    Text("·")
                        .foregroundStyle(.secondary)
                    Button("显示") {
                        showHiddenSpecialCharts()
                    }
                    .foregroundStyle(theme.primaryColor(for: colorScheme))
                }
                .font(.footnote)
            }
        }
        .textCase(nil)
    }

    // MARK: - Quick Filter Strip

    private var quickFilterStrip: some View {
        let primaryColor = theme.primaryColor(for: colorScheme)
        let primaryFg = theme.primaryButtonForegroundColor(for: colorScheme)
        let softTint = theme.softTintColor(for: colorScheme)
        let chipBg = Color(.secondarySystemGroupedBackground)
        let chipBorder = Color(.separator).opacity(0.45)

        let lovedActive = currentOption.onlyShowLoved
        let lovedFg = colorScheme == .dark
            ? SongRGBColor(hex: 0xFF6961).swiftUIColor
            : SongRGBColor(hex: 0xD92D20).swiftUIColor
        let lovedBg = Color.red.opacity(colorScheme == .dark ? 0.22 : 0.14)

        let playedActive = currentOption.hideNotPlayed
        let sortActive = currentOption.sortEnabled
        let facetChips = SongListLogic.activeFacetChips(from: currentOption)
        let currentPreset = SongListLogic.currentPreset(of: currentOption)
        let availablePresets = SongListLogic.availableSortPresets(
            for: currentOption,
            hasScores: isMaimai ? !maiBestMap.isEmpty : !chuBestMap.isEmpty
        )

        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                // Applied level / genre / version conditions first, then quick toggles, then sort.
                ForEach(facetChips) { chip in
                    Button {
                        clearFacetChip(chip.facet)
                    } label: {
                        HStack(spacing: 5) {
                            Text(chip.label)
                            Image(systemName: "xmark")
                                .font(.caption2.weight(.bold))
                                .opacity(0.78)
                        }
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(primaryColor)
                        .padding(.horizontal, 11)
                        .frame(minHeight: 32)
                        .background(Capsule().fill(softTint))
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(Text("移除\(chip.label)筛选"))
                }

                Button {
                    toggleLovedFilter()
                } label: {
                    Label("喜爱", systemImage: lovedActive ? "heart.fill" : "heart")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(lovedActive ? lovedFg : Color.primary)
                        .padding(.horizontal, 11)
                        .frame(minHeight: 32)
                        .background(Capsule().fill(lovedActive ? lovedBg : chipBg))
                        .overlay(
                            Capsule().strokeBorder(
                                lovedActive ? Color.clear : chipBorder,
                                lineWidth: 0.5
                            )
                        )
                }
                .buttonStyle(.borderless)
                .accessibilityAddTraits(lovedActive ? [.isSelected] : [])

                Button {
                    toggleHideNotPlayedFilter()
                } label: {
                    Label("已游玩", systemImage: "checkmark")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(playedActive ? primaryFg : Color.primary)
                        .padding(.horizontal, 11)
                        .frame(minHeight: 32)
                        .background(Capsule().fill(playedActive ? primaryColor : chipBg))
                        .overlay(
                            Capsule().strokeBorder(
                                playedActive ? Color.clear : chipBorder,
                                lineWidth: 0.5
                            )
                        )
                }
                .buttonStyle(.borderless)
                .accessibilityAddTraits(playedActive ? [.isSelected] : [])

                Button {
                    withAnimation(reduceMotion ? nil : .snappy) { showsConstant.toggle() }
                } label: {
                    Label("定数", systemImage: "number")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(showsConstant ? primaryFg : Color.primary)
                        .padding(.horizontal, 11)
                        .frame(minHeight: 32)
                        .background(Capsule().fill(showsConstant ? primaryColor : chipBg))
                        .overlay(
                            Capsule().strokeBorder(
                                showsConstant ? Color.clear : chipBorder,
                                lineWidth: 0.5
                            )
                        )
                }
                .buttonStyle(.borderless)
                .accessibilityAddTraits(showsConstant ? [.isSelected] : [])

                Menu {
                    ForEach(availablePresets) { preset in
                        Button {
                            applySortPreset(preset)
                        } label: {
                            if currentPreset == preset {
                                Label(preset.title, systemImage: "checkmark")
                            } else {
                                Text(preset.title)
                            }
                        }
                    }

                    Divider()

                    Button("更多排序选项…") {
                        showFilterView = true
                    }

                    if sortActive {
                        Button("关闭排序", role: .destructive) {
                            disableSort()
                        }
                    }
                } label: {
                    Label(
                        SongListLogic.sortChipLabel(option: currentOption, isMaimai: isMaimai),
                        systemImage: "arrow.up.arrow.down"
                    )
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(sortActive ? primaryColor : Color.primary)
                    .padding(.horizontal, 11)
                    .frame(minHeight: 32)
                    .background(Capsule().fill(sortActive ? softTint : chipBg))
                    .overlay(
                        Capsule().strokeBorder(
                            sortActive ? Color.clear : chipBorder,
                            lineWidth: 0.5
                        )
                    )
                }
                .accessibilityAddTraits(sortActive ? [.isSelected] : [])

                if SongListLogic.isShuffleActive(currentOption) {
                    Button {
                        reshuffle()
                    } label: {
                        Label("重新洗牌", systemImage: "shuffle")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(primaryColor)
                            .padding(.horizontal, 11)
                            .frame(minHeight: 32)
                            .background(Capsule().fill(softTint))
                    }
                    .buttonStyle(.borderless)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 2)
        }
        .sensoryFeedback(.selection, trigger: currentOption)
    }

    // MARK: - Actions

    private func updateCurrentOption(_ mutate: (inout SongListFilterOptions) -> Void) {
        if isMaimai {
            mutate(&maiOption)
        } else {
            mutate(&chuOption)
        }
    }

    private func toggleLovedFilter() {
        updateCurrentOption { $0.onlyShowLoved.toggle() }
    }

    private func toggleHideNotPlayedFilter() {
        updateCurrentOption { $0.hideNotPlayed.toggle() }
    }

    private func clearFacetChip(_ facet: SongListFilterFacet) {
        updateCurrentOption { SongListLogic.clearFacet(facet, in: &$0) }
    }

    private func applySortPreset(_ preset: SongListSortPreset) {
        updateCurrentOption { SongListLogic.apply(preset: preset, to: &$0) }
    }

    private func disableSort() {
        updateCurrentOption { SongListLogic.disableSort(&$0) }
    }

    private func reshuffle() {
        shuffleSeed = Self.newSeed()
        refresh()
    }

    private func applyOptions(_ applied: SongListFilterOptions) {
        if SongListLogic.isShuffleActive(applied) && !SongListLogic.isShuffleActive(currentOption) {
            shuffleSeed = Self.newSeed()
        }
        updateCurrentOption { $0 = applied }
    }

    private func showHiddenSpecialCharts() {
        let isMaimai = isMaimai
        updateCurrentOption {
            if isMaimai { $0.hideUtage = false } else { $0.hideWorldsEnd = false }
        }
    }

    private func resetAll() {
        searchText = ""
        appliedSearchText = ""
        updateCurrentOption { $0 = SongListFilterOptions() }
        refresh()
    }

    private static func newSeed() -> UInt64 {
        UInt64.random(in: 1...UInt64.max)
    }

    // MARK: - Search

    private func debounceSearch(for text: String) async {
        let delay = SongListLogic.searchDebounceDelay(for: text)
        if delay > 0 {
            try? await Task.sleep(nanoseconds: delay)
            guard !Task.isCancelled else { return }
        }
        applySearchIfNeeded(text)
    }

    private func applySearchIfNeeded(_ text: String) {
        guard SongListLogic.searchNeedsRefresh(applied: appliedSearchText, new: text) else {
            appliedSearchText = text
            return
        }
        appliedSearchText = text
        refresh()
    }

    // MARK: - Data Sync & Pre-indexing

    private func syncWithSourceIfNeeded() {
        let current = currentSource
        let kinds = SongListSourceChange.diff(old: lastSource, new: current)
        guard !kinds.isEmpty else { return }
        lastSource = current

        if kinds.contains(.library) {
            maiDuplicateTitles = SongListFilter.duplicateTitles(in: current.maiSongs)
            maiVersionTitleByIndex = Dictionary(
                current.versionList.map { ($0.version / 100, $0.title) },
                uniquingKeysWith: { first, _ in first }
            )
        }
        if kinds.contains(.scores) {
            chuBestMap = SongListLogic.buildChunithmBestMap(best: current.chuBest)
            maiBestMap = SongListLogic.buildMaimaiBestMap(best: current.maiBest)
        }
        if kinds.contains(.favorites) {
            chuFavIds = SongListLogic.buildFavSet(favList: current.chuFavList)
            maiFavIds = SongListLogic.buildFavSet(favList: current.maiFavList)
        }
        rebuildContexts(from: current)

        if SongListSourceChange.needsListRebuild(kinds, onlyShowLoved: currentOption.onlyShowLoved) {
            refresh()
        }
    }

    private func rebuildContexts(from source: SongListSourceSnapshot) {
        let chuPlayed = Set(source.chuBest.compactMap { entry -> Int? in
            let id = entry.associatedSong?.musicID ?? entry.musicId
            return id > 0 ? id : nil
        })
        let maiPlayed = Set(source.maiBest.compactMap { entry -> Int? in
            let id = entry.associatedSong?.musicId ?? entry.musicId
            return id > 0 ? id : nil
        })
        chuContext = SongListFilter.ChunithmContext(
            favIds: chuFavIds,
            playedIds: chuPlayed,
            bestScores: chuBestMap,
            versionList: SongListLogic.chunithmVersionOptions(
                preferred: user.chunithm.custom.versionList,
                musics: source.chuMusics
            )
        )
        maiContext = SongListFilter.MaimaiContext(
            favIds: maiFavIds,
            playedIds: maiPlayed,
            versionList: source.versionList,
            genreList: source.genreList,
            bestScores: maiBestMap
        )
    }

    func refresh() {
        guard let chuContext, let maiContext else { return }
        let query = appliedSearchText
        if !isMaimai {
            chuSongList = SongListFilter.chunithm(
                songs: user.data.chunithm.musics,
                option: chuOption,
                searchText: query,
                context: chuContext,
                shuffleSeed: shuffleSeed
            )
            hiddenSpecialCount = computeHiddenSpecialCount(
                option: chuOption,
                resultCount: chuSongList.count
            ) { probe in
                SongListFilter.count(songs: user.data.chunithm.musics, option: probe, searchText: query, context: chuContext)
            }
        } else {
            maiSongList = SongListFilter.maimai(
                songs: user.data.maimai.songlist,
                option: maiOption,
                searchText: query,
                context: maiContext,
                shuffleSeed: shuffleSeed
            )
            hiddenSpecialCount = computeHiddenSpecialCount(
                option: maiOption,
                resultCount: maiSongList.count
            ) { probe in
                SongListFilter.count(songs: user.data.maimai.songlist, option: probe, searchText: query, context: maiContext)
            }
        }
        hasBuiltList = true
    }

    /// Only counts again (with the special charts shown) when the answer can be used: an empty result,
    /// or a facet that targets special charts.
    private func computeHiddenSpecialCount(
        option: SongListFilterOptions,
        resultCount: Int,
        countWithSpecialShown: (SongListFilterOptions) -> Int
    ) -> Int {
        guard SongListLogic.hidesSpecialCharts(option: option, isMaimai: isMaimai) else { return 0 }
        let utageTitle = user.data.maimai.genreList.first { $0.genre == "宴会場" }?.title
        let relevant = resultCount == 0
            || SongListLogic.selectionTargetsSpecialCharts(option: option, isMaimai: isMaimai, utageGenreTitle: utageTitle)
        guard relevant else { return 0 }
        var probe = option
        if isMaimai { probe.hideUtage = false } else { probe.hideWorldsEnd = false }
        return SongListLogic.hiddenSpecialCount(
            option: option,
            isMaimai: isMaimai,
            resultCount: resultCount,
            countWithSpecialShown: countWithSpecialShown(probe)
        )
    }

    private func previewMatchCount(for previewOption: SongListFilterOptions) -> Int {
        let query = appliedSearchText
        if !isMaimai {
            guard let chuContext else { return 0 }
            return SongListFilter.count(
                songs: user.data.chunithm.musics,
                option: previewOption,
                searchText: query,
                context: chuContext
            )
        } else {
            guard let maiContext else { return 0 }
            return SongListFilter.count(
                songs: user.data.maimai.songlist,
                option: previewOption,
                searchText: query,
                context: maiContext
            )
        }
    }
}
