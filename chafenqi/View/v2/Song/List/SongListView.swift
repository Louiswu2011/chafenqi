//
//  SongListView.swift
//  chafenqi
//
//  Redesigned iOS 17 song catalog view with quick filter strip, insetGrouped list,
//  and native filter & sort sheet.
//

import SwiftUI

@MainActor
private struct SongListSourceSignature: Equatable {
    let mode: Int
    let chuMusicCount: Int
    let chuBestCount: Int
    let chuFavList: String
    let maiSongCount: Int
    let maiBestCount: Int
    let maiFavList: String

    init(user: CFQNUser) {
        self.mode = user.currentMode
        self.chuMusicCount = user.data.chunithm.musics.count
        self.chuBestCount = user.chunithm.best.count
        self.chuFavList = user.remoteOptions.chunithmFavList
        self.maiSongCount = user.data.maimai.songlist.count
        self.maiBestCount = user.maimai.best.count
        self.maiFavList = user.remoteOptions.maimaiFavList
    }
}

struct SongListView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var user: CFQNUser

    @State private var showFilterView: Bool = false
    @State private var searchText: String = ""

    @State private var chuSongList: [ChunithmMusicData] = []
    @State private var maiSongList: [MaimaiSongData] = []

    @State private var chuPlayedId: [Int] = []
    @State private var maiPlayedId: [Int] = []
    @State private var chuBestMap: [Int: [Int: SongListBestSummary]] = [:]
    @State private var maiBestMap: [Int: [Int: SongListBestSummary]] = [:]
    @State private var chuFavIds: Set<String> = []
    @State private var maiFavIds: Set<String> = []
    @State private var maiDuplicateTitles: Set<String> = []

    @State private var chuOption: SongListFilterOptions = SongListFilterOptions()
    @State private var maiOption: SongListFilterOptions = SongListFilterOptions()
    @State private var lastSourceSignature: SongListSourceSignature? = nil

    private var isMaimai: Bool {
        user.currentMode == 1
    }

    private var theme: SongGameTheme {
        SongGameTheme(isMaimai: isMaimai)
    }

    private var currentOption: SongListFilterOptions {
        isMaimai ? maiOption : chuOption
    }

    private var currentOptionBinding: Binding<SongListFilterOptions> {
        isMaimai ? $maiOption : $chuOption
    }

    private var activeFilterCount: Int {
        SongListLogic.activeFilterCount(option: currentOption, isMaimai: isMaimai)
    }

    private var isFilterOrSearchActive: Bool {
        SongListLogic.isFilterOrSearchActive(
            option: currentOption,
            searchText: searchText,
            isMaimai: isMaimai
        )
    }

    private var isSourceEmpty: Bool {
        isMaimai ? user.data.maimai.songlist.isEmpty : user.data.chunithm.musics.isEmpty
    }

    private var currentResultCount: Int {
        isMaimai ? maiSongList.count : chuSongList.count
    }

    private var currentSourceSignature: SongListSourceSignature {
        SongListSourceSignature(user: user)
    }

    var body: some View {
        Group {
            if isSourceEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(.systemGroupedBackground))
            } else {
                List {
                    Section {
                        quickFilterStrip
                            .listRowInsets(EdgeInsets(top: 2, leading: 0, bottom: 2, trailing: 0))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }

                    if isFilterOrSearchActive {
                        Section {
                            songListSectionContent
                        } header: {
                            resultHeaderBar
                        }
                    } else {
                        Section {
                            songListSectionContent
                        }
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
                selection: currentOptionBinding,
                showFilterView: $showFilterView,
                matchCountProvider: { previewOption in
                    previewMatchCount(for: previewOption)
                }
            )
        }
        .analyticsScreen(name: "songlist_screen")
        .onAppear {
            syncWithSourceIfNeeded()
        }
        .onChange(of: currentSourceSignature) { _, _ in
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
        .onChange(of: searchText) { _, _ in
            refresh()
        }
        .onSubmit(of: .search) {
            refresh()
        }
    }

    // MARK: - List Content & Header

    @ViewBuilder
    private var songListSectionContent: some View {
        if currentResultCount == 0 {
            ContentUnavailableView {
                Label("未找到匹配曲目", systemImage: "magnifyingglass")
            } description: {
                Text("尝试调整关键词或清除部分筛选条件")
            } actions: {
                Button("清除筛选与搜索") {
                    resetAll()
                }
                .buttonStyle(.borderedProminent)
                .foregroundStyle(theme.primaryButtonForegroundColor(for: colorScheme))
            }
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
                    isLoved: chuFavIds.contains(String(entry.musicID))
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
                    isLoved: maiFavIds.contains(String(entry.musicId))
                )
            }
        }
    }

    private var resultHeaderBar: some View {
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

        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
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
                    handleSortQuickChipTap()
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
                .buttonStyle(.borderless)
                .accessibilityAddTraits(sortActive ? [.isSelected] : [])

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
                    showFilterView = true
                } label: {
                    Label("更多筛选", systemImage: "slider.horizontal.3")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .padding(.horizontal, 11)
                        .frame(minHeight: 32)
                        .background(Capsule().fill(chipBg))
                        .overlay(Capsule().strokeBorder(chipBorder, lineWidth: 0.5))
                }
                .buttonStyle(.borderless)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 2)
        }
        .sensoryFeedback(.selection, trigger: currentOption)
    }

    // MARK: - Actions & Pre-indexing

    private func toggleLovedFilter() {
        if isMaimai {
            maiOption.onlyShowLoved.toggle()
        } else {
            chuOption.onlyShowLoved.toggle()
        }
    }

    private func toggleHideNotPlayedFilter() {
        if isMaimai {
            maiOption.hideNotPlayed.toggle()
        } else {
            chuOption.hideNotPlayed.toggle()
        }
    }

    private func handleSortQuickChipTap() {
        if isMaimai {
            if !SongListLogic.toggleQuickMasterConstantSort(option: &maiOption) {
                showFilterView = true
            }
        } else {
            if !SongListLogic.toggleQuickMasterConstantSort(option: &chuOption) {
                showFilterView = true
            }
        }
    }

    private func clearFacetChip(_ facet: SongListFilterFacet) {
        if isMaimai {
            SongListLogic.clearFacet(facet, in: &maiOption)
        } else {
            SongListLogic.clearFacet(facet, in: &chuOption)
        }
    }

    private func resetAll() {
        searchText = ""
        if isMaimai {
            maiOption = SongListFilterOptions()
        } else {
            chuOption = SongListFilterOptions()
        }
    }

    private func syncWithSourceIfNeeded() {
        let current = currentSourceSignature
        guard let previous = lastSourceSignature else {
            loadVar()
            lastSourceSignature = current
            return
        }

        guard current != previous else { return }

        let onlyFavChanged =
            current.mode == previous.mode &&
            current.chuMusicCount == previous.chuMusicCount &&
            current.chuBestCount == previous.chuBestCount &&
            current.maiSongCount == previous.maiSongCount &&
            current.maiBestCount == previous.maiBestCount

        if onlyFavChanged {
            chuFavIds = SongListLogic.buildFavSet(favList: user.remoteOptions.chunithmFavList)
            maiFavIds = SongListLogic.buildFavSet(favList: user.remoteOptions.maimaiFavList)
            lastSourceSignature = current
            if currentOption.onlyShowLoved {
                refresh()
            }
        } else {
            loadVar()
            lastSourceSignature = current
        }
    }

    func loadVar() {
        chuPlayedId = user.chunithm.best.compactMap { entry in
            let id = entry.associatedSong?.musicID ?? entry.musicId
            return id > 0 ? id : nil
        }
        maiPlayedId = user.maimai.best.compactMap { entry in
            let id = entry.associatedSong?.musicId ?? entry.musicId
            return id > 0 ? id : nil
        }
        chuBestMap = SongListLogic.buildChunithmBestMap(best: user.chunithm.best)
        maiBestMap = SongListLogic.buildMaimaiBestMap(best: user.maimai.best)
        chuFavIds = SongListLogic.buildFavSet(favList: user.remoteOptions.chunithmFavList)
        maiFavIds = SongListLogic.buildFavSet(favList: user.remoteOptions.maimaiFavList)
        maiDuplicateTitles = SongListFilter.duplicateTitles(in: user.data.maimai.songlist)
        refresh()
    }

    func refresh() {
        if !isMaimai {
            let context = SongListFilter.ChunithmContext(
                favList: user.remoteOptions.chunithmFavList,
                playedIds: chuPlayedId,
                bestScores: chuBestMap
            )
            chuSongList = SongListFilter.chunithm(
                songs: user.data.chunithm.musics,
                option: chuOption,
                searchText: searchText,
                context: context
            )
        } else {
            let context = SongListFilter.MaimaiContext(
                option: maiOption,
                favList: user.remoteOptions.maimaiFavList,
                playedIds: maiPlayedId,
                versionList: user.data.maimai.versionList,
                genreList: user.data.maimai.genreList,
                bestScores: maiBestMap
            )
            maiSongList = SongListFilter.maimai(
                songs: user.data.maimai.songlist,
                option: maiOption,
                searchText: searchText,
                context: context
            )
        }
    }

    private func previewMatchCount(for previewOption: SongListFilterOptions) -> Int {
        var countOnlyOption = previewOption
        countOnlyOption.sortEnabled = false
        if !isMaimai {
            let context = SongListFilter.ChunithmContext(
                favList: user.remoteOptions.chunithmFavList,
                playedIds: chuPlayedId,
                bestScores: chuBestMap
            )
            return SongListFilter.chunithm(
                songs: user.data.chunithm.musics,
                option: countOnlyOption,
                searchText: searchText,
                context: context
            ).count
        } else {
            let context = SongListFilter.MaimaiContext(
                option: countOnlyOption,
                favList: user.remoteOptions.maimaiFavList,
                playedIds: maiPlayedId,
                versionList: user.data.maimai.versionList,
                genreList: user.data.maimai.genreList,
                bestScores: maiBestMap
            )
            return SongListFilter.maimai(
                songs: user.data.maimai.songlist,
                option: countOnlyOption,
                searchText: searchText,
                context: context
            ).count
        }
    }
}
