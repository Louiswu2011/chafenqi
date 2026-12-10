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
    var sections: [RecentSessionSection<RecentListEntry>]
    var totalFilteredCount: Int
    var totalSourceCount: Int
    var renderedCount: Int

    var hasMore: Bool { renderedCount < totalFilteredCount }

    static let empty = RecentListViewData(
        sections: [],
        totalFilteredCount: 0,
        totalSourceCount: 0,
        renderedCount: 0
    )
}

/// Filtered index for the active game. Rebuilt only when source, filter or mode changes;
/// paging appends rows from it.
private enum RecentActiveIndex {
    case maimai(RecentFilteredIndex<UserMaimaiRecentScoreEntry>)
    case chunithm(RecentFilteredIndex<UserChunithmRecentScoreEntry>)
}

extension RecentSourceSnapshot {
    @MainActor
    init(user: CFQNUser) {
        self.init(
            maiRecent: user.maimai.recent,
            chuRecent: user.chunithm.recent,
            maiSongs: user.data.maimai.songlist
        )
    }
}

struct RecentListView: View {
    @ObservedObject var user: CFQNUser
    @ObservedObject private var alertToast = AlertToastModel.shared

    @State private var filter = RecentPlayFilter()
    @State private var hasBuilt = false
    @State private var cachedDuplicateTitles: Set<String> = []
    @State private var lastSource: RecentSourceSnapshot?
    @State private var activeIndex: RecentActiveIndex?
    @State private var viewData = RecentListViewData.empty
    @State private var pageToken = 0
    /// Clock used for "今天/昨天" headers; refreshed on day change, time zone change and foregrounding.
    @State private var headerNow = Date()
    @Environment(\.scenePhase) private var scenePhase

    private static let pageSize = 30

    /// Keep `init` trivial: the list view is created while its parent builds its body, so the
    /// catalog scan and grouping happen after first appearance (`buildInitialIfNeeded`).
    init(user: CFQNUser) {
        self.user = user
    }

    private var isMaimai: Bool {
        user.currentMode == 1
    }

    private var theme: SongGameTheme {
        SongGameTheme(isMaimai: isMaimai)
    }

    private var sourceSnapshot: RecentSourceSnapshot {
        RecentSourceSnapshot(user: user)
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
            (4, "Ultima"),
            (RecentPlayFilter.chunithmWorldsEndIndex, "World's End")
        ]
    }

    var body: some View {
        List {
            if !hasBuilt {
                Section {
                    HStack {
                        Spacer()
                        ProgressView()
                        Spacer()
                    }
                    .frame(minHeight: 200)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }
            } else if viewData.totalSourceCount == 0 {
                Section {
                    ContentUnavailableView(
                        "暂无游玩记录",
                        systemImage: "clock.arrow.circlepath",
                        description: Text("传分后可在此查看你的最近动态")
                    )
                    .frame(maxWidth: .infinity, minHeight: 320)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }
            } else if viewData.sections.isEmpty {
                Section {
                    noMatchView
                        .frame(maxWidth: .infinity, minHeight: 320)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
            } else {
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
                        HStack {
                            Text(section.dynamicTitleText(now: headerNow))
                            Spacer()
                            Text(section.countText)
                        }
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .textCase(nil)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(section.dynamicHeaderText(now: headerNow))
                    }
                }

                if viewData.hasMore {
                    Section {
                        HStack {
                            Spacer()
                            ProgressView()
                            Spacer()
                        }
                        .id(pageToken)
                        .listRowBackground(Color.clear)
                        .task(id: pageToken) {
                            await Task.yield()
                            guard !Task.isCancelled else { return }
                            loadMoreIfNeeded()
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .refreshable {
            await refreshRecords()
        }
        .navigationTitle("最近动态")
        .navigationBarTitleDisplayMode(.large)
        .searchable(
            text: $filter.query,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: RecentPlayFilter.searchPrompt
        )
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                filterMenu
            }
        }
        .task {
            buildInitialIfNeeded()
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            headerNow = Date()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name.NSSystemTimeZoneDidChange)) { _ in
            headerNow = Date()
            // Day boundaries depend on the time zone, so regroup.
            if hasBuilt { rebuildIndexAndFirstPage() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { headerNow = Date() }
        }
        .onChange(of: user.currentMode) { _, _ in
            guard hasBuilt else { return }
            rebuildIndexAndFirstPage()
        }
        .onChange(of: filter) { _, _ in
            guard hasBuilt else { return }
            rebuildIndexAndFirstPage()
        }
        .onChange(of: sourceSnapshot) { _, _ in
            guard hasBuilt else { return }
            refreshForSourceChange()
        }
        .toast(isPresenting: $alertToast.show) {
            alertToast.toast
        }
        .analyticsScreen(name: "recent_list_screen")
    }

    private var noMatchView: some View {
        let actions = filter.emptyResultActions
        return ContentUnavailableView {
            Label("无匹配记录", systemImage: "magnifyingglass")
        } description: {
            Text("没有符合当前搜索或筛选条件的游玩记录")
        } actions: {
            if actions.contains(.clearSearch) {
                Button("清除搜索") {
                    filter.clearSearch()
                }
                .buttonStyle(.borderedProminent)
            }
            if actions.contains(.resetFilters) {
                Button("重置筛选") {
                    filter.resetFilters()
                }
                .buttonStyle(.bordered)
            }
        }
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

    private func buildInitialIfNeeded() {
        guard !hasBuilt else { return }
        let snapshot = sourceSnapshot
        cachedDuplicateTitles = RecentPlayLogic.duplicateMaimaiTitles(in: snapshot.maiSongs)
        lastSource = snapshot
        rebuildIndexAndFirstPage()
        hasBuilt = true
    }

    private func refreshForSourceChange() {
        let snapshot = sourceSnapshot
        let kinds = RecentSourceChange.diff(old: lastSource, new: snapshot)
        guard !kinds.isEmpty else { return }
        if kinds.contains(.library) {
            cachedDuplicateTitles = RecentPlayLogic.duplicateMaimaiTitles(in: snapshot.maiSongs)
        }
        lastSource = snapshot
        rebuildIndexAndFirstPage()
    }

    /// Full rebuild: refilter, recount days, and render the first page.
    private func rebuildIndexAndFirstPage() {
        let calendar = Calendar.current
        if user.currentMode == 1 {
            activeIndex = .maimai(RecentPlayLogic.maimaiIndex(
                entries: user.maimai.recent, filter: filter, calendar: calendar
            ))
        } else {
            activeIndex = .chunithm(RecentPlayLogic.chunithmIndex(
                entries: user.chunithm.recent, filter: filter, calendar: calendar
            ))
        }
        var data = RecentListViewData.empty
        data.totalSourceCount = user.currentMode == 1 ? user.maimai.recent.count : user.chunithm.recent.count
        viewData = data
        appendRows(upTo: Self.pageSize)
    }

    /// Appends rows `[renderedCount, target)` to the existing sections.
    private func appendRows(upTo target: Int) {
        guard let activeIndex else { return }
        let calendar = Calendar.current
        var data = viewData
        let start = data.renderedCount
        switch activeIndex {
        case .maimai(let index):
            data.totalFilteredCount = index.totalFilteredCount
            let titles = cachedDuplicateTitles
            RecentPlayLogic.appendRows(to: &data.sections, index: index, range: start..<target, calendar: calendar) {
                RecentPlayLogic.maimaiRow(element: $0, duplicateTitles: titles, calendar: calendar) { RecentListEntry.maimai($0) }
            }
        case .chunithm(let index):
            data.totalFilteredCount = index.totalFilteredCount
            RecentPlayLogic.appendRows(to: &data.sections, index: index, range: start..<target, calendar: calendar) {
                RecentPlayLogic.chunithmRow(element: $0, calendar: calendar) { RecentListEntry.chunithm($0) }
            }
        }
        data.renderedCount = min(target, data.totalFilteredCount)
        viewData = data
    }

    private func loadMoreIfNeeded() {
        guard viewData.hasMore else { return }
        appendRows(upTo: viewData.renderedCount + Self.pageSize)
        pageToken += 1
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

struct RecentPlayRowView<Entry>: View {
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
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.accessibilitySummary)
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
