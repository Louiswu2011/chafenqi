//
//  DeltaDetailView.swift
//  chafenqi
//

import SwiftUI

/// D4 Single attendance day detail view with `<`/`>` day stepper, breakdown filtering, and recent play preview.
struct DeltaDetailView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @ObservedObject var user: CFQNUser

    private let sessions: [DeltaSessionItem]
    private let fallbackTitle: String

    @State private var currentIndex: Int
    @State private var highlightedGrade: String?

    init(user: CFQNUser) {
        self.user = user
        let built = Self.buildSessions(for: user)
        self.sessions = built
        self.fallbackTitle = ""
        _currentIndex = State(initialValue: max(built.count - 1, 0))
    }

    init(
        user: CFQNUser,
        dateString: String = "",
        chuLog: CFQChunithmDayRecords.CFQChunithmDayRecord
    ) {
        self.user = user
        self.fallbackTitle = dateString
        let allChu = DeltaRedesignLogic.chunithmSessions(
            from: user.chunithm.custom.dayRecords,
            pricePerTrack: user.chuPricePerTrack
        )
        if let idx = allChu.firstIndex(where: { Calendar.current.isDate($0.date, inSameDayAs: chuLog.date) }) {
            self.sessions = allChu
            _currentIndex = State(initialValue: idx)
        } else {
            var box = CFQChunithmDayRecords()
            box.records = [chuLog]
            box.dayPlayed = 1
            let single = DeltaRedesignLogic.chunithmSessions(
                from: box,
                pricePerTrack: user.chuPricePerTrack
            )
            self.sessions = single
            _currentIndex = State(initialValue: 0)
        }
    }

    init(
        user: CFQNUser,
        dateString: String = "",
        maiLog: CFQMaimaiDayRecords.CFQMaimaiDayRecord
    ) {
        self.user = user
        self.fallbackTitle = dateString
        let allMai = DeltaRedesignLogic.maimaiSessions(
            from: user.maimai.custom.dayRecords,
            pricePerTrack: user.maiPricePerTrack
        )
        if let idx = allMai.firstIndex(where: { Calendar.current.isDate($0.date, inSameDayAs: maiLog.date) }) {
            self.sessions = allMai
            _currentIndex = State(initialValue: idx)
        } else {
            var box = CFQMaimaiDayRecords()
            box.records = [maiLog]
            box.dayPlayed = 1
            let single = DeltaRedesignLogic.maimaiSessions(
                from: box,
                pricePerTrack: user.maiPricePerTrack
            )
            self.sessions = single
            _currentIndex = State(initialValue: 0)
        }
    }

    init(
        user: CFQNUser,
        sessions: [DeltaSessionItem],
        initialIndex: Int
    ) {
        self.user = user
        self.sessions = sessions
        self.fallbackTitle = ""
        let clamped = sessions.isEmpty ? 0 : min(max(initialIndex, 0), sessions.count - 1)
        _currentIndex = State(initialValue: clamped)
    }

    private var currentSession: DeltaSessionItem? {
        guard sessions.indices.contains(currentIndex) else { return nil }
        return sessions[currentIndex]
    }

    private var canGoPrevious: Bool {
        currentIndex > 0
    }

    private var canGoNext: Bool {
        currentIndex < sessions.count - 1
    }

    private var activeFilter: DeltaPlayFilter {
        if let highlightedGrade {
            return .grade(highlightedGrade)
        }
        return .all
    }

    private var duplicateMaimaiTitles: Set<String> {
        RecentPlayLogic.duplicateMaimaiTitles(in: user.data.maimai.songlist)
    }

    var body: some View {
        Group {
            if let session = currentSession {
                sessionScrollContent(for: session)
            } else {
                ContentUnavailableView(
                    "暂无出勤数据",
                    systemImage: "calendar.badge.exclamationmark"
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(.systemGroupedBackground))
            }
        }
        .navigationTitle(currentSession?.d4NavigationTitle ?? (fallbackTitle.isEmpty ? "出勤详情" : fallbackTitle))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                HStack(spacing: 4) {
                    Button {
                        stepSession(by: -1)
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.subheadline.weight(.semibold))
                            .frame(width: 30, height: 30)
                    }
                    .disabled(!canGoPrevious)
                    .accessibilityLabel("前一次出勤")

                    Button {
                        stepSession(by: 1)
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.subheadline.weight(.semibold))
                            .frame(width: 30, height: 30)
                    }
                    .disabled(!canGoNext)
                    .accessibilityLabel("后一次出勤")
                }
            }
        }
        .sensoryFeedback(.selection, trigger: currentIndex)
        .sensoryFeedback(.selection, trigger: highlightedGrade)
        .onChange(of: currentIndex) { _, _ in
            highlightedGrade = nil
        }
    }

    private func sessionScrollContent(for session: DeltaSessionItem) -> some View {
        let theme = session.theme
        let breakdown: DeltaDayBreakdown = if session.isMaimai {
            DeltaDayBreakdownLogic.maimaiBreakdown(from: session.maimaiEntries)
        } else {
            DeltaDayBreakdownLogic.chunithmBreakdown(from: session.chunithmEntries)
        }

        return ScrollView {
            VStack(spacing: 16) {
                DeltaDaySummaryCard(session: session)

                DeltaDayBreakdownCard(
                    breakdown: breakdown,
                    theme: theme,
                    highlightedGrade: $highlightedGrade
                )

                recentPreviewCard(for: session)
            }
            .frame(maxWidth: horizontalSizeClass == .regular ? 680 : .infinity)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .background(Color(.systemGroupedBackground))
    }

    private func recentPreviewCard(for session: DeltaSessionItem) -> some View {
        let accentColor = session.theme.primaryColor(for: colorScheme)

        return VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text("游玩记录")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.primary)

                if let highlightedGrade {
                    Text("仅看 \(highlightedGrade)")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(accentColor)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(session.theme.softTintColor(for: colorScheme), in: Capsule())
                }

                Spacer(minLength: 8)

                NavigationLink {
                    DeltaPlayList(
                        user: user,
                        session: session,
                        initialFilter: activeFilter
                    )
                } label: {
                    HStack(spacing: 2) {
                        Text("显示全部")
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(accentColor)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)

            Color(.separator)
                .frame(height: 0.5)

            if session.isMaimai {
                maimaiPreviewRows(for: session)
            } else {
                chunithmPreviewRows(for: session)
            }

            if session.playCount > 0 {
                Color(.separator)
                    .frame(height: 0.5)

                NavigationLink {
                    DeltaPlayList(
                        user: user,
                        session: session,
                        initialFilter: activeFilter
                    )
                } label: {
                    HStack(spacing: 4) {
                        Text("查看当日全部 \(session.playCount) 曲")
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(accentColor)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .background(
            Color(.secondarySystemGroupedBackground),
            in: .rect(cornerRadius: 20, style: .continuous)
        )
        .clipShape(.rect(cornerRadius: 20, style: .continuous))
    }

    @ViewBuilder
    private func maimaiPreviewRows(for session: DeltaSessionItem) -> some View {
        let filtered = DeltaPlayListLogic.maimaiEntries(
            from: session.maimaiEntries,
            filter: activeFilter,
            sort: .timeDesc
        )
        let items = DeltaPlayListLogic.maimaiRowItems(
            from: Array(filtered.prefix(6)),
            duplicateTitles: duplicateMaimaiTitles
        )

        if items.isEmpty {
            emptyPreviewPlaceholder
        } else {
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    NavigationLink {
                        RecentDetail(user: user, maiEntry: item.entry)
                    } label: {
                        HStack(spacing: 8) {
                            RecentPlayRowView(item: item, theme: session.theme)

                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)

                    if index < items.count - 1 {
                        Color(.separator)
                            .frame(height: 0.5)
                            .padding(.leading, 78)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func chunithmPreviewRows(for session: DeltaSessionItem) -> some View {
        let filtered = DeltaPlayListLogic.chunithmEntries(
            from: session.chunithmEntries,
            filter: activeFilter,
            sort: .timeDesc
        )
        let items = DeltaPlayListLogic.chunithmRowItems(
            from: Array(filtered.prefix(6))
        )

        if items.isEmpty {
            emptyPreviewPlaceholder
        } else {
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    NavigationLink {
                        RecentDetail(user: user, chuEntry: item.entry)
                    } label: {
                        HStack(spacing: 8) {
                            RecentPlayRowView(item: item, theme: session.theme)

                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)

                    if index < items.count - 1 {
                        Color(.separator)
                            .frame(height: 0.5)
                            .padding(.leading, 78)
                    }
                }
            }
        }
    }

    private var emptyPreviewPlaceholder: some View {
        Text("当日暂无符合条件的游玩记录")
            .font(.footnote)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
    }

    private func stepSession(by offset: Int) {
        let next = currentIndex + offset
        guard sessions.indices.contains(next) else { return }
        if reduceMotion {
            currentIndex = next
        } else {
            withAnimation(.snappy(duration: 0.22)) {
                currentIndex = next
            }
        }
    }

    private static func buildSessions(for user: CFQNUser) -> [DeltaSessionItem] {
        if user.currentMode == 1 {
            return DeltaRedesignLogic.maimaiSessions(
                from: user.maimai.custom.dayRecords,
                pricePerTrack: user.maiPricePerTrack
            )
        } else {
            return DeltaRedesignLogic.chunithmSessions(
                from: user.chunithm.custom.dayRecords,
                pricePerTrack: user.chuPricePerTrack
            )
        }
    }
}

#Preview {
    NavigationStack {
        DeltaDetailView(user: CFQNUser())
    }
}
