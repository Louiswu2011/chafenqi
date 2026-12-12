//
//  DeltaPlayList.swift
//  chafenqi
//

import SwiftUI

/// D5 Full day play list with `.searchable`, game-aware filter chips, and sort toggle.
struct DeltaPlayList: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ObservedObject var user: CFQNUser

    private let chuEntries: UserChunithmRecentScores?
    private let maiEntries: UserMaimaiRecentScores?
    private let sessionDate: Date?
    private let explicitTimeRangeText: String?

    @State private var query = ""
    @State private var activeFilter: DeltaPlayFilter
    @State private var sort: DeltaPlaySort = .timeDesc

    init(
        user: CFQNUser,
        chuLog: UserChunithmRecentScores,
        sessionDate: Date? = nil,
        timeRangeText: String? = nil,
        initialFilter: DeltaPlayFilter = .all
    ) {
        self.user = user
        self.chuEntries = chuLog
        self.maiEntries = nil
        self.sessionDate = sessionDate
        self.explicitTimeRangeText = timeRangeText
        _activeFilter = State(initialValue: initialFilter)
    }

    init(
        user: CFQNUser,
        maiLog: UserMaimaiRecentScores,
        sessionDate: Date? = nil,
        timeRangeText: String? = nil,
        initialFilter: DeltaPlayFilter = .all
    ) {
        self.user = user
        self.chuEntries = nil
        self.maiEntries = maiLog
        self.sessionDate = sessionDate
        self.explicitTimeRangeText = timeRangeText
        _activeFilter = State(initialValue: initialFilter)
    }

    init(
        user: CFQNUser,
        session: DeltaSessionItem,
        initialFilter: DeltaPlayFilter = .all
    ) {
        self.user = user
        if session.isMaimai {
            self.maiEntries = session.maimaiEntries
            self.chuEntries = nil
        } else {
            self.chuEntries = session.chunithmEntries
            self.maiEntries = nil
        }
        self.sessionDate = session.date
        self.explicitTimeRangeText = session.timeRangeText
        _activeFilter = State(initialValue: initialFilter)
    }

    private var isMaimai: Bool {
        maiEntries != nil
    }

    private var theme: SongGameTheme {
        SongGameTheme(isMaimai: isMaimai)
    }

    private var accentColor: Color {
        theme.primaryColor(for: colorScheme)
    }

    private var navigationTitleText: String {
        if let sessionDate {
            return DeltaPlayListLogic.navigationTitle(for: sessionDate)
        }
        if let firstMai = maiEntries?.first, firstMai.timestamp > 0 {
            return DeltaPlayListLogic.navigationTitle(
                for: Date(timeIntervalSince1970: TimeInterval(firstMai.timestamp))
            )
        }
        if let firstChu = chuEntries?.first, firstChu.timestamp > 0 {
            return DeltaPlayListLogic.navigationTitle(
                for: Date(timeIntervalSince1970: TimeInterval(firstChu.timestamp))
            )
        }
        return "当日游玩"
    }

    private var resolvedTimeRangeText: String {
        if let explicitTimeRangeText, !explicitTimeRangeText.isEmpty {
            return explicitTimeRangeText
        }
        if let maiEntries {
            return DeltaRedesignLogic.timeRangeText(from: maiEntries.map(\.timestamp))
        }
        if let chuEntries {
            return DeltaRedesignLogic.timeRangeText(from: chuEntries.map(\.timestamp))
        }
        return "—"
    }

    private var filterChips: [DeltaPlayFilterChip] {
        if let maiEntries {
            return DeltaPlayListLogic.maimaiChips(for: maiEntries, activeFilter: activeFilter)
        }
        if let chuEntries {
            return DeltaPlayListLogic.chunithmChips(for: chuEntries, activeFilter: activeFilter)
        }
        return []
    }

    private var duplicateMaimaiTitles: Set<String> {
        RecentPlayLogic.duplicateMaimaiTitles(in: user.data.maimai.songlist)
    }

    var body: some View {
        VStack(spacing: 0) {
            filterHeaderBar

            contentArea
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(navigationTitleText)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(
            text: $query,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: DeltaPlayListLogic.searchPrompt
        )
        .sensoryFeedback(.selection, trigger: activeFilter)
        .sensoryFeedback(.selection, trigger: sort)
    }

    private var filterHeaderBar: some View {
        VStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(filterChips) { chip in
                        let isSelected = activeFilter == chip.filter
                        Button {
                            let nextFilter: DeltaPlayFilter = (isSelected && chip.filter != .all) ? .all : chip.filter
                            if reduceMotion {
                                activeFilter = nextFilter
                            } else {
                                withAnimation(.snappy(duration: 0.2)) {
                                    activeFilter = nextFilter
                                }
                            }
                        } label: {
                            Text(chip.label)
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .foregroundStyle(isSelected ? theme.primaryButtonForegroundColor(for: colorScheme) : .secondary)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(
                                    isSelected ? accentColor : Color(.secondarySystemGroupedBackground),
                                    in: Capsule()
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }

            HStack {
                Text(resolvedTimeRangeText)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)

                Spacer(minLength: 8)

                Button {
                    if reduceMotion {
                        sort = sort.next
                    } else {
                        withAnimation(.snappy(duration: 0.2)) {
                            sort = sort.next
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.up.arrow.down")
                            .font(.caption2.weight(.semibold))
                        Text(sort.title)
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(accentColor)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 18)
        }
        .padding(.top, 6)
        .padding(.bottom, 8)
        .background(Color(.systemGroupedBackground))
    }

    @ViewBuilder
    private var contentArea: some View {
        if let maiEntries {
            let filtered = DeltaPlayListLogic.maimaiEntries(
                from: maiEntries,
                query: query,
                filter: activeFilter,
                sort: sort
            )
            let rows = DeltaPlayListLogic.maimaiRowItems(
                from: filtered,
                duplicateTitles: duplicateMaimaiTitles
            )
            if rows.isEmpty {
                emptyFilterView
            } else {
                List {
                    Section {
                        ForEach(rows) { item in
                            NavigationLink {
                                RecentDetail(user: user, maiEntry: item.entry)
                            } label: {
                                RecentPlayRowView(item: item, theme: theme)
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .contentMargins(.top, 4, for: .scrollContent)
            }
        } else if let chuEntries {
            let filtered = DeltaPlayListLogic.chunithmEntries(
                from: chuEntries,
                query: query,
                filter: activeFilter,
                sort: sort
            )
            let rows = DeltaPlayListLogic.chunithmRowItems(from: filtered)
            if rows.isEmpty {
                emptyFilterView
            } else {
                List {
                    Section {
                        ForEach(rows) { item in
                            NavigationLink {
                                RecentDetail(user: user, chuEntry: item.entry)
                            } label: {
                                RecentPlayRowView(item: item, theme: theme)
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .contentMargins(.top, 4, for: .scrollContent)
            }
        } else {
            emptyFilterView
        }
    }

    private var emptyFilterView: some View {
        ContentUnavailableView {
            Label("无匹配记录", systemImage: "magnifyingglass")
        } description: {
            Text("试试清空关键词或切换筛选条件")
        } actions: {
            if !query.isEmpty || activeFilter != .all {
                Button("重置筛选") {
                    query = ""
                    activeFilter = .all
                }
                .buttonStyle(.bordered)
                .tint(accentColor)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
    }
}
