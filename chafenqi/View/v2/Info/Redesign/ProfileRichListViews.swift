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
    var alignment: VerticalAlignment = .center
    let theme: SongGameTheme
    @ViewBuilder let detail: () -> Accessory
    @ViewBuilder let trailing: () -> Trailing

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .top, spacing: 12) {
                        ProfileThumbnail(url: url)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(title)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                            detail()
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    RecentFlowLayout(spacing: 8, lineSpacing: 6) {
                        if let badge {
                            ProfileLevelChip(text: badge, theme: theme)
                        }
                        trailing()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                HStack(alignment: alignment, spacing: 12) {
                    ProfileThumbnail(url: url)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(title)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                            if let badge {
                                ProfileLevelChip(text: badge, theme: theme)
                                    .fixedSize()
                            }
                        }
                        detail()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    trailing()
                }
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - I3 maimai partners

struct ProfileMaimaiPartnerListView: View {
    let items: [ProfileMaimaiPartnerItem]
    private let areas: [String]

    @State private var searchText = ""
    @State private var filter = ProfileListFilter()
    @State private var sort = ProfileMaimaiPartnerLogic.Sort.area
    @State private var preview: ProfilePreviewItem?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let theme = SongGameTheme.maimai

    init(characters: [UserMaimaiCharacterEntry]) {
        let mapped = ProfileMaimaiPartnerLogic.items(characters)
        self.items = mapped
        self.areas = ProfileCollectionLogic.areas(mapped) { $0.member.area }
    }

    private var chipOptions: [ProfileChipOption<String>] {
        [ProfileChipOption(title: "全部区域", count: items.count, value: nil)]
            + areas.map {
                ProfileChipOption(title: $0, count: nil, value: $0)
            }
    }

    var body: some View {
        let visible = ProfileMaimaiPartnerLogic.filtered(items, filter: filter)

        List {
            Section {
                ProfileChipRow(options: chipOptions, selection: $filter.area, theme: theme)
            }
            .profileChipRowStyle()

            switch sort {
            case .area:
                ForEach(ProfileMaimaiPartnerLogic.areaSections(visible), id: \.area) { group in
                    Section {
                        ForEach(group.items) { item in
                            row(item.member, showArea: false)
                        }
                    } header: {
                        Text(ProfileMaimaiPartnerLogic.areaHeader(area: group.area, count: group.items.count))
                    }
                }
            case .level:
                if !visible.isEmpty {
                    Section {
                        ForEach(ProfileMaimaiPartnerLogic.sortedByLevel(visible)) { item in
                            row(item.member, showArea: true)
                        }
                    } header: {
                        Text(ProfileMaimaiPartnerLogic.levelHeader(count: visible.count))
                    }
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
                ProfileFilterEmptyView(filter: $filter, theme: theme, emptyTitle: "暂无旅行伙伴")
            }
        }
        .profileSearchable(text: $searchText, prompt: "搜索旅行伙伴名称或所属区域")
        .profileDebouncedFilterQuery($searchText, filter: $filter)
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

    @ViewBuilder
    private func row(_ member: UserMaimaiCharacterEntry, showArea: Bool) -> some View {
        let url = URL(string: member.url)
        let level = ProfileHomeLogic.levelText(member.level)
        let text = ProfileMaimaiPartnerLogic.rowDescription(area: member.area, description: member.description, showArea: showArea)
        let content = ProfileMediaRow(
            url: url,
            title: member.name,
            badge: ProfileMaimaiPartnerLogic.isInParty(member) ? "已编入" : nil,
            theme: theme
        ) {
            if !text.isEmpty {
                Text(text)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
            }
        } trailing: {
            HStack(spacing: 8) {
                if !level.isEmpty {
                    ProfileLevelChip(text: level, theme: theme)
                }
                if url != nil {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
            }
        }

        if let url {
            Button {
                let subtitle = [member.area, level].filter { !$0.isEmpty }.joined(separator: " · ")
                preview = ProfilePreviewItem(title: member.name, subtitle: subtitle, url: url)
            } label: {
                content
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("轻点查看大图")
        } else {
            content
        }
    }
}

// MARK: - I8 chunithm characters

struct ProfileChunithmCharacterListView: View {
    let items: [ProfileChunithmCharacterItem]

    @State private var searchText = ""
    @State private var debouncedQuery = ""
    @State private var sort = ProfileChunithmListLogic.Sort.defaultOrder
    @State private var preview: ProfilePreviewItem?
    @Environment(\.colorScheme) private var colorScheme

    private let theme = SongGameTheme.chunithm

    init(characters: [UserChunithmCharacterEntry]) {
        self.items = ProfileChunithmListLogic.characterItems(characters)
    }

    var body: some View {
        let searched = ProfileCollectionLogic.search(items, query: debouncedQuery) { [$0.character.name] }
        let visible = ProfileChunithmListLogic.sorted(searched, sort: sort) {
            ProfileChunithmListLogic.characterSortLevel(rank: $0.character.rank)
        }

        List {
            if !visible.isEmpty {
                Section {
                    ForEach(visible) { item in
                        row(item.character)
                    }
                } header: {
                    Text(ProfileChunithmListLogic.characterHeader(count: visible.count))
                }
            }
        }
        .settingsListStyle()
        .scrollContentBackground(.hidden)
        .profileReadableWidth()
        .background(Color(.systemGroupedBackground))
        .overlay {
            if visible.isEmpty {
                ProfileQueryEmptyView(query: debouncedQuery, emptyTitle: "暂无角色")
            }
        }
        .profileSearchable(text: $searchText, prompt: "搜索角色名称")
        .profileDebouncedQuery(searchText, debouncedQuery: $debouncedQuery)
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

    @ViewBuilder
    private func row(_ character: UserChunithmCharacterEntry) -> some View {
        let url = URL(string: ProfileHomeLogic.chunithmAvatarURL(character.url))
        let fraction = ProfileMisc.clampedExp(character.exp)
        let levelText = ProfileChunithmListLogic.characterLevelText(rank: character.rank)
        let content = ProfileMediaRow(
            url: url,
            title: character.name,
            badge: character.current ? "当前角色" : nil,
            theme: theme
        ) {
            ProgressView(value: fraction)
                .tint(theme.primaryColor(for: colorScheme))
                .accessibilityLabel("经验")
                .accessibilityValue(ProfileFormat.percent(fraction))
        } trailing: {
            HStack(spacing: 8) {
                if !levelText.isEmpty {
                    ProfileLevelChip(text: levelText, theme: theme)
                }
                if url != nil {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
            }
        }

        if let url {
            Button {
                preview = ProfilePreviewItem(
                    title: character.name,
                    subtitle: levelText.isEmpty ? nil : levelText,
                    url: url
                )
            } label: {
                content
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("轻点查看大图")
        } else {
            content
        }
    }
}

// MARK: - I9 chunithm skills

struct ProfileChunithmSkillListView: View {
    let items: [ProfileChunithmSkillItem]

    @State private var searchText = ""
    @State private var debouncedQuery = ""
    @State private var sort = ProfileChunithmListLogic.Sort.defaultOrder
    @State private var expanded: String?

    private let theme = SongGameTheme.chunithm

    init(skills: [UserChunithmSkillEntry]) {
        self.items = ProfileChunithmListLogic.skillItems(skills)
    }

    var body: some View {
        let searched = ProfileCollectionLogic.search(items, query: debouncedQuery) { [$0.skill.name, $0.skill.description] }
        let visible = ProfileChunithmListLogic.sorted(searched, sort: sort) { $0.skill.level }

        List {
            if !visible.isEmpty {
                Section {
                    ForEach(visible) { item in
                        ProfileChunithmSkillRow(
                            item: item,
                            theme: theme,
                            isExpanded: expanded == item.id
                        ) {
                            // One-frame switch: animating the row height made the list bounce.
                            var transaction = Transaction()
                            transaction.disablesAnimations = true
                            withTransaction(transaction) {
                                expanded = ProfileChunithmListLogic.toggledExpansion(current: expanded, tapped: item.id)
                            }
                        }
                    }
                } header: {
                    Text(ProfileChunithmListLogic.skillHeader(count: visible.count))
                }
            }
        }
        .settingsListStyle()
        .scrollContentBackground(.hidden)
        .profileReadableWidth()
        .background(Color(.systemGroupedBackground))
        .overlay {
            if visible.isEmpty {
                ProfileQueryEmptyView(query: debouncedQuery, emptyTitle: "暂无技能")
            }
        }
        .profileSearchable(text: $searchText, prompt: "搜索技能名称或效果说明")
        .profileDebouncedQuery(searchText, debouncedQuery: $debouncedQuery)
        .navigationTitle("技能")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                sortMenu(selection: $sort)
            }
        }
    }
}

private struct ProfileChunithmSkillRow: View {
    let item: ProfileChunithmSkillItem
    let theme: SongGameTheme
    let isExpanded: Bool
    let onToggle: () -> Void

    @State private var isTruncated = false

    private var canExpand: Bool { isTruncated || isExpanded }

    var body: some View {
        if canExpand {
            Button(action: onToggle) {
                rowContent
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(isExpanded ? "已展开" : "已折叠")
            .accessibilityHint(isExpanded ? "轻点收起说明" : "轻点展开完整说明")
        } else {
            rowContent
        }
    }

    private var rowContent: some View {
        ProfileMediaRow(
            url: URL(string: item.skill.url),
            title: item.skill.name,
            badge: item.skill.current ? "装备中" : nil,
            alignment: .top,
            theme: theme
        ) {
            if !item.skill.description.isEmpty {
                descriptionView
            }
        } trailing: {
            HStack(spacing: 8) {
                ProfileLevelChip(text: "Lv.\(item.skill.level)", theme: theme)
                if canExpand {
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                        .animation(nil, value: isExpanded)
                        .accessibilityHidden(true)
                }
            }
        }
    }

    private var descriptionView: some View {
        Text(item.skill.description)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .contentTransition(.identity)
            .lineLimit(isExpanded ? nil : 2)
            .fixedSize(horizontal: false, vertical: true)
            .background {
                if !isExpanded {
                    GeometryReader { constrainedGeo in
                        Text(item.skill.description)
                            .font(.footnote)
                            .lineLimit(nil)
                            .fixedSize(horizontal: false, vertical: true)
                            .background {
                                GeometryReader { fullGeo in
                                    Color.clear
                                        .onAppear {
                                            updateTruncation(
                                                width: constrainedGeo.size.width,
                                                fullHeight: fullGeo.size.height,
                                                constrainedHeight: constrainedGeo.size.height
                                            )
                                        }
                                        .onChange(of: fullGeo.size.height) { _, newFull in
                                            updateTruncation(
                                                width: constrainedGeo.size.width,
                                                fullHeight: newFull,
                                                constrainedHeight: constrainedGeo.size.height
                                            )
                                        }
                                        .onChange(of: constrainedGeo.size.height) { _, newConstrained in
                                            updateTruncation(
                                                width: constrainedGeo.size.width,
                                                fullHeight: fullGeo.size.height,
                                                constrainedHeight: newConstrained
                                            )
                                        }
                                        .onChange(of: constrainedGeo.size.width) { _, newWidth in
                                            updateTruncation(
                                                width: newWidth,
                                                fullHeight: fullGeo.size.height,
                                                constrainedHeight: constrainedGeo.size.height
                                            )
                                        }
                                }
                            }
                            .frame(width: constrainedGeo.size.width, alignment: .leading)
                            .hidden()
                    }
                }
            }
    }

    private func updateTruncation(width: CGFloat, fullHeight: CGFloat, constrainedHeight: CGFloat) {
        guard width > 0 else { return }
        let truncated = ProfileChunithmListLogic.isSkillDescriptionTruncated(
            description: item.skill.description,
            fullHeight: fullHeight,
            constrainedHeight: constrainedHeight
        )
        if isTruncated != truncated {
            isTruncated = truncated
        }
    }
}

// MARK: - I12 chunithm tickets

struct ProfileChunithmTicketListView: View {
    let heldItems: [ProfileChunithmTicketItem]

    @State private var searchText = ""
    @State private var debouncedQuery = ""

    private let theme = SongGameTheme.chunithm

    init(tickets: [UserChunithmTicketEntry]) {
        self.heldItems = ProfileChunithmListLogic.heldTicketItems(tickets)
    }

    var body: some View {
        let visible = ProfileCollectionLogic.search(heldItems, query: debouncedQuery) { [$0.ticket.name, $0.ticket.description] }

        List {
            if !visible.isEmpty {
                Section {
                    ForEach(visible) { item in
                        ProfileTicketRow(item: item)
                    }
                } header: {
                    Text(ProfileChunithmListLogic.ticketHeader(visible.map(\.ticket)))
                }
            }
        }
        .settingsListStyle()
        .scrollContentBackground(.hidden)
        .profileReadableWidth()
        .background(Color(.systemGroupedBackground))
        .overlay {
            if visible.isEmpty {
                ProfileQueryEmptyView(query: debouncedQuery, emptyTitle: "暂无功能票")
            }
        }
        .profileSearchable(text: $searchText, prompt: "搜索功能票名称或效果")
        .profileDebouncedQuery(searchText, debouncedQuery: $debouncedQuery)
        .navigationTitle("功能票")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Shows the whole ticket artwork (aspect fit, fixed height). Falls back to image-above-text when the text column would get too narrow.
private struct ProfileTicketRow: View {
    let item: ProfileChunithmTicketItem

    @State private var loaded: ProfileLoadedImage?
    @State private var rowWidth: CGFloat = 0

    private var url: URL? { URL(string: item.ticket.url) }
    private var aspectRatio: CGFloat? {
        guard let image = loaded?.image(matching: url), image.size.height > 0 else { return nil }
        return image.size.width / image.size.height
    }

    var body: some View {
        let layout = ProfileChunithmListLogic.ticketLayout(imageAspectRatio: aspectRatio, rowWidth: rowWidth)
        Group {
            switch layout {
            case .sideBySide:
                HStack(alignment: .center, spacing: 12) {
                    artwork
                    text
                    ProfileCountPill(text: ProfileChunithmListLogic.ticketCountText(item.ticket.count))
                }
            case .stacked:
                VStack(alignment: .leading, spacing: 8) {
                    artwork
                    HStack(alignment: .top, spacing: 12) {
                        text
                        ProfileCountPill(text: ProfileChunithmListLogic.ticketCountText(item.ticket.count))
                    }
                }
            }
        }
        .padding(.vertical, 4)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { rowWidth = $0 }
    }

    private var artwork: some View {
        ProfileRemoteImage(url: url, contentMode: .fit, maxPixelSize: 360, loadedImage: $loaded)
            .frame(width: ProfileChunithmListLogic.ticketImageWidth(aspectRatio: aspectRatio), height: ProfileChunithmListLogic.ticketImageHeight)
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(item.ticket.name)
                .font(.subheadline.weight(.semibold))
            if !item.ticket.description.isEmpty {
                Text(item.ticket.description)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
