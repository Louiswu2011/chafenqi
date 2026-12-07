//
//  SongListFilterView.swift
//  chafenqi
//
//  Redesigned iOS 17 filter & sort sheet for SongListView.
//

import SwiftUI

struct SongListFilterView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    @ObservedObject var user: CFQNUser
    @Binding var selection: SongListFilterOptions
    @Binding var showFilterView: Bool
    private let matchCountProvider: ((SongListFilterOptions) -> Int)?

    init(
        user: CFQNUser,
        selection: Binding<SongListFilterOptions>,
        showFilterView: Binding<Bool>,
        matchCountProvider: ((SongListFilterOptions) -> Int)? = nil
    ) {
        self.user = user
        self._selection = selection
        self._showFilterView = showFilterView
        self.matchCountProvider = matchCountProvider
    }

    private var isMaimai: Bool {
        user.currentMode == 1
    }

    private var theme: SongGameTheme {
        SongGameTheme(isMaimai: isMaimai)
    }

    private var primaryColor: Color {
        theme.primaryColor(for: colorScheme)
    }

    private var primaryForegroundColor: Color {
        theme.primaryButtonForegroundColor(for: colorScheme)
    }

    private var levelOptions: [String] {
        if isMaimai {
            return SongListLogic.maimaiLevelOptions(
                preferred: user.data.maimai.levelList,
                songs: user.data.maimai.songlist
            )
        }
        return SongListLogic.chunithmLevelOptions(
            preferred: user.chunithm.custom.levelList,
            musics: user.data.chunithm.musics
        )
    }

    private var genreOptions: [String] {
        if isMaimai {
            return user.data.maimai.genreList.map(\.title).filter { !$0.isEmpty }
        }
        return SongListLogic.chunithmGenreOptions(
            preferred: user.chunithm.custom.genreList,
            musics: user.data.chunithm.musics
        )
    }

    private var versionOptions: [String] {
        if isMaimai {
            return user.data.maimai.versionList.map(\.title).filter { !$0.isEmpty }
        }
        return SongListLogic.chunithmVersionOptions(
            preferred: user.chunithm.custom.versionList,
            musics: user.data.chunithm.musics
        )
    }

    private var shortDifficultyNames: [String] {
        SongListLogic.difficultyShortNames(isMaimai: isMaimai)
    }

    private var hasActiveFilters: Bool {
        SongListLogic.activeFilterCount(option: selection, isMaimai: isMaimai) > 0
    }

    private var matchedCount: Int {
        if let matchCountProvider {
            return matchCountProvider(selection)
        }
        if isMaimai {
            let played = user.maimai.best.compactMap { entry -> Int? in
                let id = entry.associatedSong?.musicId ?? entry.musicId
                return id > 0 ? id : nil
            }
            let ctx = SongListFilter.MaimaiContext(
                option: selection,
                favList: user.remoteOptions.maimaiFavList,
                playedIds: played,
                versionList: user.data.maimai.versionList,
                genreList: user.data.maimai.genreList
            )
            return SongListFilter.maimai(
                songs: user.data.maimai.songlist,
                option: selection,
                searchText: "",
                context: ctx
            ).count
        } else {
            let played = user.chunithm.best.compactMap { entry -> Int? in
                let id = entry.associatedSong?.musicID ?? entry.musicId
                return id > 0 ? id : nil
            }
            let ctx = SongListFilter.ChunithmContext(
                favList: user.remoteOptions.chunithmFavList,
                playedIds: played
            )
            return SongListFilter.chunithm(
                songs: user.data.chunithm.musics,
                option: selection,
                searchText: "",
                context: ctx
            ).count
        }
    }

    var body: some View {
        NavigationStack {
            List {
                facetSection(
                    title: "等级",
                    options: levelOptions,
                    selections: $selection.levelSelection
                )

                facetSection(
                    title: "分类",
                    options: genreOptions,
                    selections: $selection.genreSelection
                )

                facetSection(
                    title: "收录版本",
                    options: versionOptions,
                    selections: $selection.versionSelection
                )

                sortSection

                displayOptionsSection
            }
            .listStyle(.insetGrouped)
            .tint(primaryColor)
            .navigationTitle("筛选与排序")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("重置", role: .destructive) {
                        reset()
                    }
                    .foregroundStyle(hasActiveFilters ? Color.red : Color.secondary)
                    .disabled(!hasActiveFilters)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        closeSheet()
                    }
                    .fontWeight(.semibold)
                }
            }
            .safeAreaInset(edge: .bottom) {
                bottomApplyBar
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .sensoryFeedback(.selection, trigger: selection)
    }

    // MARK: - Facet Chip Sections

    @ViewBuilder
    private func facetSection(
        title: String,
        options: [String],
        selections: Binding<[String]>
    ) -> some View {
        Section {
            if options.isEmpty {
                Text("暂无可选项")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                FlowChipLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                    ForEach(options, id: \.self) { option in
                        let isSelected = selections.wrappedValue.contains(option)
                        Button {
                            toggleSelection(option, in: &selections.wrappedValue)
                        } label: {
                            Text(option)
                                .font(.footnote.weight(.semibold).monospacedDigit())
                                .foregroundStyle(isSelected ? primaryForegroundColor : Color.primary)
                                .lineLimit(1)
                                .padding(.horizontal, 11)
                                .frame(minHeight: 32)
                                .background(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .fill(isSelected ? primaryColor : Color(.tertiarySystemGroupedBackground))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .strokeBorder(
                                            isSelected ? Color.clear : Color(.separator).opacity(0.6),
                                            lineWidth: 0.5
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                    }
                }
                .padding(.vertical, 4)
            }
        } header: {
            HStack {
                Text(title)
                Spacer()
                Text(selections.wrappedValue.isEmpty ? "全部" : "已选 \(selections.wrappedValue.count) 项")
                    .foregroundStyle(selections.wrappedValue.isEmpty ? Color.secondary : primaryColor)
            }
            .font(.footnote.weight(.semibold))
            .textCase(nil)
        }
    }

    // MARK: - Sort Section

    private var sortSection: some View {
        Section {
            Toggle("启用排序", isOn: $selection.sortEnabled)

            if selection.sortEnabled {
                VStack(alignment: .leading, spacing: 8) {
                    Text("排序依据")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    Picker("排序依据", selection: $selection.sortBy) {
                        ForEach(CFQSortKey.allCases) { key in
                            Text(key.rawValue).tag(key)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                .padding(.vertical, 4)

                VStack(alignment: .leading, spacing: 8) {
                    Text("排序方向")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    Picker("排序方向", selection: $selection.sortOrientation) {
                        Text(CFQSortMethod.descent.rawValue).tag(CFQSortMethod.descent)
                        Text(CFQSortMethod.ascent.rawValue).tag(CFQSortMethod.ascent)
                        Text(CFQSortMethod.random.rawValue).tag(CFQSortMethod.random)
                    }
                    .pickerStyle(.segmented)
                }
                .padding(.vertical, 4)

                if selection.sortBy != .bpm {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("目标难度")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)

                        difficultyPickerRow
                    }
                    .padding(.vertical, 4)
                }
            }
        } header: {
            Text("排序")
                .font(.footnote.weight(.semibold))
                .textCase(nil)
        }
    }

    private var difficultyPickerRow: some View {
        HStack(spacing: 6) {
            ForEach(Array(shortDifficultyNames.enumerated()), id: \.offset) { index, shortName in
                let isSelected = selection.sortDifficulty == index
                let baseColor = theme.difficultyColor(for: index)
                let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)

                Button {
                    selection.sortDifficulty = index
                } label: {
                    Text(shortName)
                        .font(.caption.weight(.bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .foregroundStyle(
                            isSelected
                                ? theme.difficultySolidForegroundColor(for: index)
                                : theme.difficultyTextColor(for: index, colorScheme: colorScheme)
                        )
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 36)
                        .background {
                            if isSelected {
                                shape.fill(baseColor)
                            } else {
                                shape
                                    .fill(baseColor.opacity(colorScheme == .dark ? 0.22 : 0.14))
                                    .overlay(shape.strokeBorder(baseColor.opacity(0.30), lineWidth: 0.5))
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(difficultyAccessibilityName(for: index)))
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
    }

    // MARK: - Display Options Section

    private var displayOptionsSection: some View {
        Section {
            Toggle("隐藏未游玩歌曲", isOn: $selection.hideNotPlayed)

            if isMaimai {
                Toggle("隐藏宴会场谱面", isOn: $selection.hideUtage)
            } else {
                Toggle("隐藏 World's End 谱面", isOn: $selection.hideWorldsEnd)
            }

            Toggle("仅显示喜爱歌曲", isOn: $selection.onlyShowLoved)
        } header: {
            Text("显示选项")
                .font(.footnote.weight(.semibold))
                .textCase(nil)
        }
    }

    // MARK: - Bottom Apply Bar

    private var bottomApplyBar: some View {
        VStack(spacing: 0) {
            Divider()
            Button {
                closeSheet()
            } label: {
                Text("显示 \(matchedCount) 首匹配曲目")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(primaryForegroundColor)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 50)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(primaryColor)
                    )
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 12)
        }
        .background(.bar)
    }

    // MARK: - Actions & Helpers

    private func toggleSelection(_ item: String, in array: inout [String]) {
        if let index = array.firstIndex(of: item) {
            array.remove(at: index)
        } else {
            array.append(item)
        }
    }

    private func difficultyAccessibilityName(for index: Int) -> String {
        if isMaimai {
            return CFQMaimaiSortDifficulty.allCases[orNil: index]?.rawValue ?? "Master"
        }
        return CFQChunithmSortDifficulty.allCases[orNil: index]?.rawValue ?? "Master"
    }

    private func closeSheet() {
        showFilterView = false
        dismiss()
    }

    func reset() {
        selection = SongListFilterOptions()
    }
}

// MARK: - Flow Chip Layout

private struct FlowChipLayout: Layout {
    var horizontalSpacing: CGFloat = 8
    var verticalSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        let placement = computeLayout(maxWidth: maxWidth, subviews: subviews)
        return placement.totalSize
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let placement = computeLayout(maxWidth: bounds.width, subviews: subviews)
        for (index, origin) in placement.origins.enumerated() where index < subviews.count {
            let point = CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y)
            let itemProposal = ProposedViewSize(
                width: bounds.width.isFinite ? bounds.width : nil,
                height: nil
            )
            subviews[index].place(at: point, anchor: .topLeading, proposal: itemProposal)
        }
    }

    private func computeLayout(
        maxWidth: CGFloat,
        subviews: Subviews
    ) -> (origins: [CGPoint], totalSize: CGSize) {
        var origins: [CGPoint] = []
        origins.reserveCapacity(subviews.count)

        let itemProposal = ProposedViewSize(
            width: maxWidth.isFinite ? maxWidth : nil,
            height: nil
        )

        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var lineHeight: CGFloat = 0
        var usedWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(itemProposal)
            if currentX > 0 && maxWidth.isFinite && currentX + size.width > maxWidth {
                currentX = 0
                currentY += lineHeight + verticalSpacing
                lineHeight = 0
            }

            origins.append(CGPoint(x: currentX, y: currentY))
            usedWidth = max(usedWidth, currentX + size.width)
            currentX += size.width + horizontalSpacing
            lineHeight = max(lineHeight, size.height)
        }

        let totalHeight = subviews.isEmpty ? 0 : currentY + lineHeight
        let resolvedWidth = maxWidth.isFinite ? maxWidth : usedWidth
        return (origins, CGSize(width: resolvedWidth, height: totalHeight))
    }
}
