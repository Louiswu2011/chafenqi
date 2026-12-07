//
//  ProfileGalleryViews.swift
//  chafenqi
//
//  Template C wide gallery (I4 / I5 / I10) and template D square grid (I13).
//

import SwiftUI

// MARK: - Template C

struct ProfileGalleryEntry: Identifiable {
    let id: String
    let name: String
    let url: String
    var description = ""
    var area = ""
    let current: Bool

    static func make(name: String, url: String, description: String = "", area: String = "", current: Bool, index: Int) -> ProfileGalleryEntry {
        ProfileGalleryEntry(
            id: ProfileCollectionLogic.stableID(name: name, url: url, index: index),
            name: name, url: url, description: description, area: area, current: current
        )
    }
}

struct ProfileGalleryView: View {
    let game: ProfileGame
    let category: String
    /// Width / height of the artwork (nameplate 3.85, background 2.35).
    let aspectRatio: CGFloat
    let entries: [ProfileGalleryEntry]

    @State private var filter = ProfileListFilter()
    @StateObject private var saver = ProfileImageSaver()

    private var theme: SongGameTheme { game == .maimai ? .maimai : .chunithm }

    private var areas: [String] {
        ProfileCollectionLogic.areas(entries) { $0.area }.filter { !$0.isEmpty }
    }

    init(maimaiNameplates list: [UserMaimaiNameplateEntry]) {
        game = .maimai
        category = "姓名框"
        aspectRatio = 3.85
        entries = list.enumerated().map {
            .make(name: $1.name, url: $1.url, description: $1.description, area: $1.area, current: $1.current, index: $0)
        }
    }

    init(maimaiFrames list: [UserMaimaiFrameEntry]) {
        game = .maimai
        category = "背景板"
        aspectRatio = 2.35
        entries = list.enumerated().map {
            .make(name: $1.name, url: $1.url, description: $1.description, area: $1.area, current: $1.current, index: $0)
        }
    }

    init(chunithmNameplates list: [UserChunithmNameplateEntry]) {
        game = .chunithm
        category = "名牌版"
        aspectRatio = 3.85
        entries = list.enumerated().map {
            .make(name: $1.name, url: $1.url, current: $1.current, index: $0)
        }
    }

    var body: some View {
        let hasDescription = entries.contains { !$0.description.isEmpty }
        let visible = ProfileGalleryLogic.filtered(entries, filter: filter, area: { $0.area }, fields: { [$0.name, $0.description] })
        let showsChips = ProfileGalleryLogic.showsAreaChips(areas: areas)

        List {
            if showsChips {
                Section {
                    ProfileChipRow(
                        options: [ProfileChipOption<String>(title: "全部", count: entries.count, value: nil)]
                            + areas.map { ProfileChipOption(title: $0, count: nil, value: $0) },
                        selection: $filter.area,
                        theme: theme
                    )
                }
                .profileChipRowStyle()
            } else if !visible.isEmpty {
                Section {} header: {
                    Text(ProfileGalleryLogic.header(category: category, count: visible.count))
                }
            }

            ForEach(visible) { entry in
                Section {
                    ProfileGalleryCard(entry: entry, aspectRatio: aspectRatio, theme: theme, saver: saver)
                        .listRowInsets(EdgeInsets())
                }
            }
        }
        .settingsListStyle()
        .scrollContentBackground(.hidden)
        .profileReadableWidth()
        .background(Color(.systemGroupedBackground))
        .listSectionSpacing(12)
        .overlay {
            if visible.isEmpty {
                ProfileFilterEmptyView(filter: $filter, theme: theme, emptyTitle: "暂无\(category)")
            }
        }
        .searchable(text: $filter.query, prompt: ProfileGalleryLogic.searchPrompt(category: category, hasDescription: hasDescription))
        .navigationTitle(category)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct ProfileGalleryCard: View {
    let entry: ProfileGalleryEntry
    let aspectRatio: CGFloat
    let theme: SongGameTheme
    @ObservedObject var saver: ProfileImageSaver

    @State private var loadedImage: ProfileLoadedImage?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var imageURL: URL? { URL(string: entry.url) }
    private var validImage: UIImage? { loadedImage?.image(matching: imageURL) }

    var body: some View {
        VStack(spacing: 0) {
            Color(.tertiarySystemFill)
                .opacity(0.55)
                .aspectRatio(aspectRatio, contentMode: .fit)
                .overlay {
                    ProfileRemoteImage(url: imageURL, contentMode: .fit, loadedImage: $loadedImage)
                }
                .clipped()
                .contextMenu {
                    Button {
                        saver.save(loadedImage, expectedURL: imageURL)
                    } label: {
                        Label("保存到相册", systemImage: "square.and.arrow.down")
                    }
                    .disabled(validImage == nil || saver.isSaving)
                }

            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    if dynamicTypeSize.isAccessibilitySize {
                        Text(entry.name)
                            .font(.subheadline.weight(.semibold))
                            .fixedSize(horizontal: false, vertical: true)
                        if entry.current {
                            ProfileLevelChip(text: ProfileGalleryLogic.currentBadge, theme: theme)
                        }
                    } else {
                        HStack(alignment: .center, spacing: 6) {
                            Text(entry.name)
                                .font(.subheadline.weight(.semibold))
                            if entry.current {
                                ProfileLevelChip(text: ProfileGalleryLogic.currentBadge, theme: theme)
                                    .fixedSize()
                            }
                        }
                    }
                    if let caption = ProfileGalleryLogic.caption(description: entry.description, area: entry.area) {
                        Text(caption)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    saver.save(loadedImage, expectedURL: imageURL)
                } label: {
                    Image(systemName: "square.and.arrow.down")
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .disabled(validImage == nil || saver.isSaving)
                .accessibilityLabel("保存\(entry.name)到相册")
            }
            .padding(.leading, 14)
            .padding(.trailing, 4)
            .padding(.vertical, 6)
        }
        .onChange(of: entry.url) { _, newURL in
            loadedImage = ProfileLoadedImage.reconciled(loadedImage, for: URL(string: newURL))
        }
    }
}

// MARK: - Template D

struct ProfileMapIconGridView: View {
    let items: [ProfileChunithmMapIconItem]

    @State private var query = ""
    @State private var preview: ProfilePreviewItem?
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private let theme = SongGameTheme.chunithm

    private var columns: [GridItem] {
        let minWidth = ProfileChunithmListLogic.mapIconMinTileWidth(
            isAccessibilitySize: dynamicTypeSize.isAccessibilitySize,
            isRegularWidth: horizontalSizeClass == .regular
        )
        return [GridItem(.adaptive(minimum: minWidth), spacing: 12, alignment: .top)]
    }

    init(mapIcons: [UserChunithmMapIconEntry]) {
        self.items = ProfileChunithmListLogic.mapIconItems(mapIcons)
    }

    var body: some View {
        let visible = ProfileCollectionLogic.search(items, query: query) { [$0.icon.name] }

        ScrollView {
            if visible.isEmpty {
                ProfileQueryEmptyView(query: query, emptyTitle: "暂无地图头像")
                    .padding(.top, 60)
                    .profileReadableWidth()
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    Text(ProfileChunithmListLogic.mapIconHeader(count: visible.count))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)
                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(visible) { item in
                            tile(item.icon)
                        }
                    }
                }
                .padding(16)
                .profileReadableWidth()
            }
        }
        .background(Color(.systemGroupedBackground))
        .searchable(text: $query, prompt: "搜索地图头像名称")
        .navigationTitle("地图头像")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $preview) { item in
            ProfileImagePreviewSheet(item: item, theme: theme)
        }
    }

    private func tile(_ icon: UserChunithmMapIconEntry) -> some View {
        let primary = theme.primaryColor(for: colorScheme)
        return Button {
            preview = ProfilePreviewItem(
                title: icon.name,
                subtitle: icon.current ? "当前头像" : nil,
                url: URL(string: icon.url)
            )
        } label: {
            VStack(spacing: 6) {
                ProfileRemoteImage(url: URL(string: icon.url), contentMode: .fill)
                    .aspectRatio(1, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay {
                        if icon.current {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(primary, lineWidth: 2)
                        }
                    }
                    .overlay(alignment: .topTrailing) {
                        if icon.current {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.title3)
                                .foregroundStyle(theme.primaryButtonForegroundColor(for: colorScheme), primary)
                                .padding(4)
                        }
                    }
                Text(icon.name)
                    .font(.caption)
                    .foregroundStyle(.primary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 2)
                    .multilineTextAlignment(.center)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(icon.current ? "\(icon.name)，当前头像" : icon.name)
    }
}
