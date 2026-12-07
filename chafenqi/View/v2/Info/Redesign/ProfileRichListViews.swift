//
//  ProfileRichListViews.swift
//  chafenqi
//
//  Template B: rich media lists (I3 maimai partners, I8 characters, I9 skills, I12 tickets).
//

import SwiftUI

// MARK: - Shared row

private struct ProfileMediaRow<Accessory: View, Trailing: View>: View {
    let url: URL?
    let title: String
    var badge: String?
    let theme: SongGameTheme
    var onThumbnailTap: (() -> Void)?
    @ViewBuilder let detail: () -> Accessory
    @ViewBuilder let trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            if let onThumbnailTap {
                Button(action: onThumbnailTap) {
                    ProfileThumbnail(url: url)
                        .frame(minWidth: 48, minHeight: 48)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("查看\(title)大图")
            } else {
                ProfileThumbnail(url: url)
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    if let badge {
                        ProfileLevelChip(text: badge, theme: theme)
                    }
                }
                detail()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing()
        }
        .padding(.vertical, 4)
    }
}

// MARK: - I3 maimai partners

struct ProfileMaimaiPartnerListView: View {
    let characters: [UserMaimaiCharacterEntry]

    @State private var filter = ProfileListFilter()
    @State private var sort = ProfileMaimaiPartnerLogic.Sort.area
    @State private var preview: ProfilePreviewItem?

    private let theme = SongGameTheme.maimai

    private var chipOptions: [ProfileChipOption<String>] {
        [ProfileChipOption(title: "全部区域", count: characters.count, value: nil)]
            + ProfileCollectionLogic.areas(characters, area: \.area).map {
                ProfileChipOption(title: $0, count: nil, value: $0)
            }
    }

    var body: some View {
        let visible = ProfileMaimaiPartnerLogic.filtered(characters, filter: filter)

        List {
            Section {
                ProfileChipRow(options: chipOptions, selection: $filter.area, theme: theme)
            }
            .profileChipRowStyle()

            switch sort {
            case .area:
                ForEach(ProfileMaimaiPartnerLogic.areaSections(visible), id: \.area) { group in
                    Section {
                        ForEach(Array(group.items.enumerated()), id: \.offset) { _, member in
                            row(member, showArea: false)
                        }
                    } header: {
                        Text(ProfileMaimaiPartnerLogic.areaHeader(area: group.area, count: group.items.count))
                    }
                }
            case .level:
                if !visible.isEmpty {
                    Section {
                        ForEach(Array(ProfileMaimaiPartnerLogic.sortedByLevel(visible).enumerated()), id: \.offset) { _, member in
                            row(member, showArea: true)
                        }
                    } header: {
                        Text(ProfileMaimaiPartnerLogic.levelHeader(count: visible.count))
                    }
                }
            }
        }
        .settingsListStyle()
        .overlay {
            if visible.isEmpty {
                ProfileFilterEmptyView(filter: $filter, theme: theme, emptyTitle: "暂无旅行伙伴")
            }
        }
        .searchable(text: $filter.query, prompt: "搜索旅行伙伴名称或所属区域")
        .navigationTitle("旅行伙伴")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Picker("排序", selection: $sort) {
                        ForEach(ProfileMaimaiPartnerLogic.Sort.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                } label: {
                    Label(sort.label, systemImage: "arrow.up.arrow.down")
                }
            }
        }
        .sheet(item: $preview) { item in
            ProfileImagePreviewSheet(item: item, theme: theme)
        }
    }

    private func row(_ member: UserMaimaiCharacterEntry, showArea: Bool) -> some View {
        let url = URL(string: member.url)
        let level = ProfileHomeLogic.levelText(member.level)
        return ProfileMediaRow(
            url: url,
            title: member.name,
            badge: ProfileMaimaiPartnerLogic.isInParty(member) ? "已编入" : nil,
            theme: theme,
            onThumbnailTap: {
                let subtitle = [member.area, level].filter { !$0.isEmpty }.joined(separator: " · ")
                preview = ProfilePreviewItem(title: member.name, subtitle: subtitle, url: url)
            }
        ) {
            let text = ProfileMaimaiPartnerLogic.rowDescription(area: member.area, description: member.description, showArea: showArea)
            if !text.isEmpty {
                Text(text)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        } trailing: {
            if !level.isEmpty {
                ProfileLevelChip(text: level, theme: theme)
            }
        }
    }
}

// MARK: - I8 chunithm characters

struct ProfileChunithmCharacterListView: View {
    let characters: [UserChunithmCharacterEntry]

    @State private var query = ""
    @State private var sort = ProfileChunithmListLogic.Sort.defaultOrder
    @State private var preview: ProfilePreviewItem?
    @Environment(\.colorScheme) private var colorScheme

    private let theme = SongGameTheme.chunithm

    var body: some View {
        let searched = ProfileCollectionLogic.search(characters, query: query) { [$0.name] }
        let visible = ProfileChunithmListLogic.sorted(searched, sort: sort) {
            ProfileChunithmListLogic.characterSortLevel(rank: $0.rank)
        }

        List {
            if !visible.isEmpty {
                Section {
                    ForEach(Array(visible.enumerated()), id: \.offset) { _, character in
                        row(character)
                    }
                } header: {
                    Text(ProfileChunithmListLogic.characterHeader(count: visible.count))
                }
            }
        }
        .settingsListStyle()
        .overlay {
            if visible.isEmpty {
                ProfileQueryEmptyView(query: query, emptyTitle: "暂无角色")
            }
        }
        .searchable(text: $query, prompt: "搜索角色名称")
        .navigationTitle("角色")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                sortMenu(selection: $sort)
            }
        }
        .sheet(item: $preview) { item in
            ProfileImagePreviewSheet(item: item, theme: theme)
        }
    }

    private func row(_ character: UserChunithmCharacterEntry) -> some View {
        let url = URL(string: ProfileHomeLogic.chunithmAvatarURL(character.url))
        let fraction = ProfileMisc.clampedExp(character.exp)
        let levelText = ProfileChunithmListLogic.characterLevelText(rank: character.rank)
        return ProfileMediaRow(
            url: url,
            title: character.name,
            badge: character.current ? "当前角色" : nil,
            theme: theme,
            onThumbnailTap: {
                preview = ProfilePreviewItem(
                    title: character.name,
                    subtitle: levelText.isEmpty ? nil : levelText,
                    url: url
                )
            }
        ) {
            ProgressView(value: fraction)
                .tint(theme.primaryColor(for: colorScheme))
                .accessibilityLabel("经验")
                .accessibilityValue(ProfileFormat.percent(fraction))
        } trailing: {
            if !levelText.isEmpty {
                ProfileLevelChip(text: levelText, theme: theme)
            }
        }
    }
}

// MARK: - I9 chunithm skills

struct ProfileChunithmSkillListView: View {
    let skills: [UserChunithmSkillEntry]

    @State private var query = ""
    @State private var sort = ProfileChunithmListLogic.Sort.defaultOrder
    @State private var expanded: String?

    private let theme = SongGameTheme.chunithm

    var body: some View {
        let searched = ProfileCollectionLogic.search(skills, query: query) { [$0.name, $0.description] }
        let visible = ProfileChunithmListLogic.sorted(searched, sort: sort) { $0.level }

        List {
            if !visible.isEmpty {
                Section {
                    ForEach(Array(visible.enumerated()), id: \.offset) { offset, skill in
                        row(skill, id: ProfileCollectionLogic.stableID(name: skill.name, url: skill.url, index: offset))
                    }
                } header: {
                    Text(ProfileChunithmListLogic.skillHeader(count: visible.count))
                }
            }
        }
        .settingsListStyle()
        .overlay {
            if visible.isEmpty {
                ProfileQueryEmptyView(query: query, emptyTitle: "暂无技能")
            }
        }
        .searchable(text: $query, prompt: "搜索技能名称或效果说明")
        .navigationTitle("技能")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                sortMenu(selection: $sort)
            }
        }
    }

    private func row(_ skill: UserChunithmSkillEntry, id: String) -> some View {
        let isExpanded = expanded == id
        return Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                expanded = ProfileChunithmListLogic.toggledExpansion(current: expanded, tapped: id)
            }
        } label: {
            ProfileMediaRow(
                url: URL(string: skill.url),
                title: skill.name,
                badge: skill.current ? "装备中" : nil,
                theme: theme
            ) {
                if !skill.description.isEmpty {
                    Text(skill.description)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(isExpanded ? nil : 2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } trailing: {
                ProfileLevelChip(text: "Lv.\(skill.level)", theme: theme)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(isExpanded ? "轻点收起说明" : "轻点展开完整说明")
    }
}

// MARK: - I12 chunithm tickets

struct ProfileChunithmTicketListView: View {
    let tickets: [UserChunithmTicketEntry]

    @State private var query = ""

    private let theme = SongGameTheme.chunithm

    var body: some View {
        let visible = ProfileCollectionLogic.search(tickets, query: query) { [$0.name, $0.description] }

        List {
            if !visible.isEmpty {
                Section {
                    ForEach(Array(visible.enumerated()), id: \.offset) { _, ticket in
                        ProfileMediaRow(
                            url: URL(string: ticket.url),
                            title: ticket.name,
                            theme: theme
                        ) {
                            if !ticket.description.isEmpty {
                                Text(ticket.description)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        } trailing: {
                            ProfileCountPill(text: ProfileChunithmListLogic.ticketCountText(ticket.count))
                        }
                    }
                } header: {
                    Text(ProfileChunithmListLogic.ticketHeader(visible))
                }
            }
        }
        .settingsListStyle()
        .overlay {
            if visible.isEmpty {
                ProfileQueryEmptyView(query: query, emptyTitle: "暂无功能票")
            }
        }
        .searchable(text: $query, prompt: "搜索功能票名称或效果")
        .navigationTitle("功能票")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Sort menu

private func sortMenu(selection: Binding<ProfileChunithmListLogic.Sort>) -> some View {
    Menu {
        Picker("排序", selection: selection) {
            ForEach(ProfileChunithmListLogic.Sort.allCases, id: \.self) { Text($0.label).tag($0) }
        }
    } label: {
        Label(selection.wrappedValue.label, systemImage: "arrow.up.arrow.down")
    }
}
