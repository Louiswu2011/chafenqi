//
//  ProfileTrophyListView.swift
//  chafenqi
//
//  Template A: trophy list (I2 maimai, I11 chunithm).
//

import SwiftUI

struct ProfileTrophyListView: View {
    let game: ProfileGame
    let items: [ProfileTrophyItem]

    @State private var searchText = ""
    @State private var filter = ProfileListFilter()
    @State private var descending = true
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var theme: SongGameTheme { game == .maimai ? .maimai : .chunithm }

    init(maimai trophies: [UserMaimaiTrophyEntry]) {
        game = .maimai
        items = ProfileTrophyLogic.items(maimai: trophies)
    }

    init(chunithm trophies: [UserChunithmTrophyEntry], currentName: String?) {
        game = .chunithm
        items = ProfileTrophyLogic.items(chunithm: trophies, currentName: currentName)
    }

    private var chipOptions: [ProfileChipOption<ProfileTrophyRarity>] {
        let counts = ProfileTrophyLogic.counts(items, query: filter.query)
        return [ProfileChipOption(title: "全部", count: counts.all, value: nil)]
            + ProfileTrophyRarity.filterOrder.map { rarity in
                let count = counts.byRarity[rarity] ?? 0
                return ProfileChipOption(
                    title: rarity.displayName(for: game),
                    count: count,
                    value: rarity,
                    isDisabled: ProfileTrophyLogic.isRarityChipDisabled(
                        count: count,
                        isSelected: filter.rarity == rarity
                    )
                )
            }
    }

    var body: some View {
        let visible = ProfileTrophyLogic.filtered(items, filter: filter)
        let sections = ProfileTrophyLogic.sections(
            ProfileTrophyLogic.sorted(visible, descending: descending),
            descending: descending
        )

        List {
            Section {
                ProfileChipRow(options: chipOptions, selection: $filter.rarity, theme: theme)
            }
            .profileChipRowStyle()

            ForEach(sections, id: \.rarity) { section in
                Section {
                    ForEach(section.items) { item in
                        row(item)
                    }
                } header: {
                    Text(ProfileTrophyLogic.sectionTitle(section.rarity, game: game, count: section.items.count))
                }
            }
        }
        .settingsListStyle()
        .profileChipFirstListSpacing()
        .scrollContentBackground(.hidden)
        .profileReadableWidth()
        .background(Color(.systemGroupedBackground))
        .overlay {
            if visible.isEmpty {
                ProfileFilterEmptyView(filter: $filter, theme: theme, emptyTitle: "暂无称号")
            }
        }
        .profileSearchable(text: $searchText, prompt: "搜索称号名称或获取条件")
        .profileDebouncedFilterQuery($searchText, filter: $filter)
        .navigationTitle("称号")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Picker("排序", selection: $descending) {
                        Text(ProfileTrophyLogic.sortLabel(descending: true)).tag(true)
                        Text(ProfileTrophyLogic.sortLabel(descending: false)).tag(false)
                    }
                } label: {
                    Label(ProfileTrophyLogic.sortLabel(descending: descending), systemImage: "arrow.up.arrow.down")
                }
            }
        }
    }

    private func row(_ item: ProfileTrophyItem) -> some View {
        Button {
            UIPasteboard.general.string = item.name
            ProfileToast.showCopied(ProfileTrophyLogic.copiedMessage(item.name))
        } label: {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    if dynamicTypeSize.isAccessibilitySize {
                        Text(item.name)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                        if item.isCurrent {
                            ProfileLevelChip(text: ProfileGalleryLogic.currentBadge, theme: theme)
                        }
                    } else {
                        HStack(spacing: 6) {
                            Text(item.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            if item.isCurrent {
                                ProfileLevelChip(text: ProfileGalleryLogic.currentBadge, theme: theme)
                                    .fixedSize()
                            }
                        }
                    }
                    if !item.description.isEmpty {
                        Text(item.description)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "doc.on.doc")
                    .font(.footnote)
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("轻点复制称号名")
    }
}
