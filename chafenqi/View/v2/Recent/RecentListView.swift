//
//  RecentListView.swift
//  chafenqi
//
//  Created for chafenqi iOS 17 recent play redesign.
//

import SwiftUI
import AlertToast

private enum RecentListEntry {
    case maimai(UserMaimaiRecentScoreEntry)
    case chunithm(UserChunithmRecentScoreEntry)
}

private struct RecentListViewData {
    let sections: [RecentSessionSection<RecentListEntry>]
    let totalFilteredCount: Int
    let hasMore: Bool
    let totalSourceCount: Int

    static let empty = RecentListViewData(
        sections: [],
        totalFilteredCount: 0,
        hasMore: false,
        totalSourceCount: 0
    )
}

@MainActor
private struct RecentSourceSignature: Equatable {
    let mode: Int
    let maiCount: Int
    let maiFirstTimestamp: Int
    let chuCount: Int
    let chuFirstTimestamp: Int
    let songListCount: Int

    init(user: CFQNUser) {
        self.mode = user.currentMode
        self.maiCount = user.maimai.recent.count
        self.maiFirstTimestamp = user.maimai.recent.first?.timestamp ?? 0
        self.chuCount = user.chunithm.recent.count
        self.chuFirstTimestamp = user.chunithm.recent.first?.timestamp ?? 0
        self.songListCount = user.data.maimai.songlist.count
    }
}

struct RecentListView: View {
    @ObservedObject var user: CFQNUser
    @ObservedObject private var alertToast = AlertToastModel.shared

    @State private var filter = RecentPlayFilter()
    @State private var visibleLimit = 30
    @State private var cachedDuplicateTitles: Set<String>
    @State private var cachedSongListCount: Int
    @State private var lastSourceSignature: RecentSourceSignature
    @State private var viewData: RecentListViewData

    private static let pageSize = 30

    init(user: CFQNUser) {
        self.user = user

        let initialFilter = RecentPlayFilter()
        let initialLimit = Self.pageSize
        let songList = user.data.maimai.songlist
        let duplicateTitles = RecentPlayLogic.duplicateMaimaiTitles(in: songList)
        let signature = RecentSourceSignature(user: user)
        let initialData = Self.makeViewData(
            user: user,
            duplicateTitles: duplicateTitles,
            filter: initialFilter,
            visibleLimit: initialLimit
        )

        _filter = State(initialValue: initialFilter)
        _visibleLimit = State(initialValue: initialLimit)
        _cachedDuplicateTitles = State(initialValue: duplicateTitles)
        _cachedSongListCount = State(initialValue: songList.count)
        _lastSourceSignature = State(initialValue: signature)
        _viewData = State(initialValue: initialData)
    }

    private var isMaimai: Bool {
        user.currentMode == 1
    }

    private var theme: SongGameTheme {
        SongGameTheme(isMaimai: isMaimai)
    }

    private var sourceSignature: RecentSourceSignature {
        RecentSourceSignature(user: user)
    }

    private var difficultyFilterOptions: [(index: Int, label: String)] {
        if isMaimai {
            return [
                (0, "Basic"),
                (1, "Advanced"),
                (2, "Expert"),
                (3, "Master"),
                (4, "Re:Master")
            ]
        }
        return [
            (0, "Basic"),
            (1, "Advanced"),
            (2, "Expert"),
            (3, "Master"),
            (4, "Ultima")
        ]
    }

    var body: some View {
        Group {
            if viewData.totalSourceCount == 0 {
                ContentUnavailableView(
                    "暂无游玩记录",
                    systemImage: "clock.arrow.circlepath",
                    description: Text("传分后可在此查看你的最近动态")
                )
            } else if viewData.sections.isEmpty {
                ContentUnavailableView {
                    Label("无匹配记录", systemImage: "magnifyingglass")
                } description: {
                    Text("没有符合当前搜索或筛选条件的游玩记录")
                } actions: {
                    Button("清除筛选") {
                        filter.resetAll()
                    }
                    .buttonStyle(.borderedProminent)
                }
            } else {
                List {
                    ForEach(viewData.sections) { section in
                        Section {
                            ForEach(section.items) { item in
                                NavigationLink {
                                    destinationView(for: item.entry)
                                } label: {
                                    RecentPlayRowView(item: item, theme: theme)
                                }
                            }
                        } header: {
                            Text(section.headerText)
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .textCase(nil)
                        }
                    }

                    if viewData.hasMore {
                        Section {
                            HStack {
                                Spacer()
                                ProgressView()
                                Spacer()
                            }
                            .id(visibleLimit)
                            .listRowBackground(Color.clear)
                            .task(id: visibleLimit) {
                                await Task.yield()
                                guard !Task.isCancelled else { return }
                                loadMoreIfNeeded()
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .refreshable {
                    await refreshRecords()
                }
            }
        }
        .navigationTitle("最近动态")
        .navigationBarTitleDisplayMode(.large)
        .searchable(
            text: $filter.query,
            placement: .navigationBarDrawer(displayMode: .automatic),
            prompt: "搜索曲名"
        )
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                filterMenu
            }
        }
        .onAppear {
            if sourceSignature != lastSourceSignature {
                rebuildViewData()
            }
        }
        .onChange(of: user.currentMode) { _, _ in
            if visibleLimit != Self.pageSize {
                visibleLimit = Self.pageSize
            } else {
                rebuildViewData()
            }
        }
        .onChange(of: filter) { _, _ in
            if visibleLimit != Self.pageSize {
                visibleLimit = Self.pageSize
            } else {
                rebuildViewData()
            }
        }
        .onChange(of: visibleLimit) { _, _ in
            rebuildViewData()
        }
        .onChange(of: sourceSignature) { _, _ in
            rebuildViewData()
        }
        .toast(isPresenting: $alertToast.show) {
            alertToast.toast
        }
        .analyticsScreen(name: "recent_list_screen")
    }

    private var filterMenu: some View {
        Menu {
            Toggle("仅看 NEW RECORD", isOn: $filter.onlyNewRecord)
            Toggle(isMaimai ? "仅看 FC / AP" : "仅看 FC / AJ", isOn: $filter.onlyFullComboOrBetter)

            Picker("按难度筛选", selection: $filter.difficultyLevelIndex) {
                Text("全部难度").tag(Int?.none)
                ForEach(difficultyFilterOptions, id: \.index) { option in
                    Text(option.label).tag(Optional(option.index))
                }
            }
            .pickerStyle(.menu)

            if filter.isActive {
                Divider()
                Button("重置筛选", role: .destructive) {
                    filter.resetFilters()
                }
            }
        } label: {
            Label(
                "筛选",
                systemImage: filter.isActive
                    ? "line.3.horizontal.decrease.circle.fill"
                    : "line.3.horizontal.decrease.circle"
            )
        }
        .accessibilityLabel(Text(filter.isActive ? "筛选（已激活）" : "筛选"))
    }

    @ViewBuilder
    private func destinationView(for entry: RecentListEntry) -> some View {
        switch entry {
        case .maimai(let maiEntry):
            RecentDetail(user: user, maiEntry: maiEntry)
        case .chunithm(let chuEntry):
            RecentDetail(user: user, chuEntry: chuEntry)
        }
    }

    private func rebuildViewData() {
        let songList = user.data.maimai.songlist
        if cachedSongListCount != songList.count {
            cachedDuplicateTitles = RecentPlayLogic.duplicateMaimaiTitles(in: songList)
            cachedSongListCount = songList.count
        }
        lastSourceSignature = sourceSignature
        viewData = Self.makeViewData(
            user: user,
            duplicateTitles: cachedDuplicateTitles,
            filter: filter,
            visibleLimit: visibleLimit
        )
    }

    private static func makeViewData(
        user: CFQNUser,
        duplicateTitles: Set<String>,
        filter: RecentPlayFilter,
        visibleLimit: Int
    ) -> RecentListViewData {
        if user.currentMode == 1 {
            let built = RecentPlayLogic.buildSections(
                entries: user.maimai.recent,
                duplicateTitles: duplicateTitles,
                filter: filter,
                visibleLimit: visibleLimit
            )
            let mappedSections = built.sections.map { section in
                RecentSessionSection(
                    id: section.id,
                    title: section.title,
                    totalCountInDay: section.totalCountInDay,
                    items: section.items.map { item in
                        RecentListRowItem(
                            id: item.id,
                            entry: RecentListEntry.maimai(item.entry),
                            title: item.title,
                            artist: item.artist,
                            coverURL: item.coverURL,
                            levelIndex: item.levelIndex,
                            difficultyBadgeText: item.difficultyBadgeText,
                            showDuplicateDXBadge: item.showDuplicateDXBadge,
                            timeText: item.timeText,
                            scoreText: item.scoreText,
                            isNewRecord: item.isNewRecord,
                            gradeText: item.gradeText,
                            statusBadgeText: item.statusBadgeText,
                            statusBadgeStyle: item.statusBadgeStyle
                        )
                    }
                )
            }
            return RecentListViewData(
                sections: mappedSections,
                totalFilteredCount: built.totalFilteredCount,
                hasMore: built.hasMore,
                totalSourceCount: user.maimai.recent.count
            )
        }

        let built = RecentPlayLogic.buildSections(
            entries: user.chunithm.recent,
            filter: filter,
            visibleLimit: visibleLimit
        )
        let mappedSections = built.sections.map { section in
            RecentSessionSection(
                id: section.id,
                title: section.title,
                totalCountInDay: section.totalCountInDay,
                items: section.items.map { item in
                    RecentListRowItem(
                        id: item.id,
                        entry: RecentListEntry.chunithm(item.entry),
                        title: item.title,
                        artist: item.artist,
                        coverURL: item.coverURL,
                        levelIndex: item.levelIndex,
                        difficultyBadgeText: item.difficultyBadgeText,
                        showDuplicateDXBadge: item.showDuplicateDXBadge,
                        timeText: item.timeText,
                        scoreText: item.scoreText,
                        isNewRecord: item.isNewRecord,
                        gradeText: item.gradeText,
                        statusBadgeText: item.statusBadgeText,
                        statusBadgeStyle: item.statusBadgeStyle
                    )
                }
            )
        }
        return RecentListViewData(
            sections: mappedSections,
            totalFilteredCount: built.totalFilteredCount,
            hasMore: built.hasMore,
            totalSourceCount: user.chunithm.recent.count
        )
    }

    private func loadMoreIfNeeded() {
        guard viewData.hasMore else { return }
        visibleLimit += Self.pageSize
    }

    private func refreshRecords() async {
        do {
            try await user.refresh()
        } catch CFQNUserError.StaleRequest {
            // Superseded by a newer request; ignore silently.
        } catch is CancellationError {
            // Pull-to-refresh cancelled by user or navigation; ignore silently.
        } catch {
            alertToast.toast = AlertToast(
                displayMode: .hud,
                type: .error(.red),
                title: "刷新失败",
                subTitle: error.localizedDescription
            )
        }
    }
}

// MARK: - List Row View

private struct RecentPlayRowView<Entry>: View {
    @Environment(\.colorScheme) private var colorScheme

    let item: RecentListRowItem<Entry>
    let theme: SongGameTheme

    var body: some View {
        HStack(spacing: 12) {
            SongCoverView(
                coverURL: item.coverURL,
                size: 52,
                cornerRadius: 12,
                withShadow: false
            )

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 5) {
                    if item.showDuplicateDXBadge {
                        Text("DX")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(SongGameTheme.maimai.primaryColor(for: colorScheme))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(
                                Capsule()
                                    .fill(SongGameTheme.maimai.softTintColor(for: colorScheme))
                            )
                            .fixedSize()
                    }

                    Text(item.title)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                }

                HStack(spacing: 6) {
                    Text(item.difficultyBadgeText)
                        .font(.caption2.weight(.bold).monospacedDigit())
                        .foregroundStyle(theme.difficultySolidForegroundColor(for: item.levelIndex))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            Capsule()
                                .fill(theme.difficultyColor(for: item.levelIndex))
                        )
                        .lineLimit(1)

                    if !item.timeText.isEmpty {
                        Text(item.timeText)
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .trailing, spacing: 5) {
                Text(item.scoreText)
                    .font(.subheadline.weight(.bold).monospacedDigit())
                    .lineLimit(1)

                HStack(spacing: 4) {
                    if item.isNewRecord {
                        RecentNewRecordBadge(compact: true)
                    }

                    if !item.gradeText.isEmpty {
                        RecentRowCompactGradeBadge(grade: item.gradeText)
                    }

                    if let statusText = item.statusBadgeText {
                        RecentRowCompactStatusBadge(
                            text: statusText,
                            style: item.statusBadgeStyle
                        )
                    }
                }
            }
            .fixedSize(horizontal: true, vertical: false)
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }
}

private struct RecentRowCompactGradeBadge: View {
    @Environment(\.colorScheme) private var colorScheme

    let grade: String

    private var normalizedGrade: String {
        grade.displayRate
    }

    private var isGoldTier: Bool {
        ["SSS+", "SSS", "SS+", "SS"].contains(normalizedGrade)
    }

    private var isOrangeTier: Bool {
        ["S+", "S"].contains(normalizedGrade)
    }

    private var foregroundColor: Color {
        if isGoldTier {
            return colorScheme == .dark
                ? SongRGBColor(hex: 0xFFD147).swiftUIColor
                : SongRGBColor(hex: 0xB87400).swiftUIColor
        } else if isOrangeTier {
            return colorScheme == .dark
                ? SongRGBColor(hex: 0xFF9F38).swiftUIColor
                : SongRGBColor(hex: 0xC65D00).swiftUIColor
        }
        return .secondary
    }

    private var backgroundColor: Color {
        if isGoldTier {
            return SongRGBColor(hex: 0xEBA800).swiftUIColor
                .opacity(colorScheme == .dark ? 0.24 : 0.16)
        } else if isOrangeTier {
            return SongRGBColor(hex: 0xF58220).swiftUIColor
                .opacity(colorScheme == .dark ? 0.24 : 0.16)
        }
        return Color(.tertiarySystemFill)
    }

    var body: some View {
        Text(normalizedGrade)
            .font(.system(size: 10, weight: .bold).monospacedDigit())
            .foregroundStyle(foregroundColor)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(backgroundColor))
            .overlay {
                if normalizedGrade == "SSS+" {
                    Capsule()
                        .strokeBorder(
                            SongRGBColor(hex: colorScheme == .dark ? 0xFFD147 : 0xEBA800).swiftUIColor.opacity(0.75),
                            lineWidth: 0.75
                        )
                }
            }
            .lineLimit(1)
    }
}

private struct RecentRowCompactStatusBadge: View {
    @Environment(\.colorScheme) private var colorScheme

    let text: String
    let style: RecentRowStatusStyle

    private var foregroundColor: Color {
        switch style {
        case .judge:
            return colorScheme == .dark
                ? SongRGBColor(hex: 0xFF9F38).swiftUIColor
                : SongRGBColor(hex: 0xC65D00).swiftUIColor
        case .sync:
            return colorScheme == .dark
                ? SongRGBColor(hex: 0x4CD9C9).swiftUIColor
                : SongRGBColor(hex: 0x0F857B).swiftUIColor
        }
    }

    private var backgroundColor: Color {
        switch style {
        case .judge:
            return SongRGBColor(hex: 0xF58220).swiftUIColor
                .opacity(colorScheme == .dark ? 0.24 : 0.16)
        case .sync:
            return SongRGBColor(hex: 0x14AEA0).swiftUIColor
                .opacity(colorScheme == .dark ? 0.24 : 0.16)
        }
    }

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(foregroundColor)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(backgroundColor))
            .lineLimit(1)
    }
}

#Preview {
    NavigationStack {
        RecentListView(user: CFQNUser())
    }
}
