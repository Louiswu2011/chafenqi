//
//  DeltaListView.swift
//  chafenqi
//

import SwiftUI

/// D1 Attendance & Delta main overview view.
struct DeltaListView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @ObservedObject var user: CFQNUser
    var onSwitchTab: ((RootTab) -> Void)? = nil

    @State private var shouldShowMarkers = true

    private var isMaimai: Bool {
        user.currentMode == 1
    }

    private var theme: SongGameTheme {
        SongGameTheme(isMaimai: isMaimai)
    }

    private var pricePerTrack: String {
        isMaimai ? user.maiPricePerTrack : user.chuPricePerTrack
    }

    private var sessions: [DeltaSessionItem] {
        if isMaimai {
            return DeltaRedesignLogic.maimaiSessions(
                from: user.maimai.custom.dayRecords,
                pricePerTrack: pricePerTrack
            )
        } else {
            return DeltaRedesignLogic.chunithmSessions(
                from: user.chunithm.custom.dayRecords,
                pricePerTrack: pricePerTrack
            )
        }
    }

    var body: some View {
        let currentSessions = sessions
        let metrics = DeltaOverviewMetrics.make(
            sessions: currentSessions,
            isMaimai: isMaimai,
            pricePerTrack: pricePerTrack
        )

        Group {
            if currentSessions.isEmpty {
                emptyStateView
            } else {
                ScrollView {
                    VStack(spacing: 16) {
                        DeltaOverviewCard(metrics: metrics)

                        DeltaTrendChartCard(
                            user: user,
                            allSessions: currentSessions,
                            isMaimai: isMaimai,
                            theme: theme,
                            showMarkers: shouldShowMarkers
                        )

                        DeltaCalendarCard(
                            user: user,
                            allSessions: currentSessions,
                            isMaimai: isMaimai,
                            theme: theme
                        )

                        DeltaMonthSessionList(
                            user: user,
                            allSessions: currentSessions,
                            theme: theme
                        )
                    }
                    .frame(maxWidth: horizontalSizeClass == .regular ? 680 : .infinity)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                }
                .background(Color(.systemGroupedBackground))
            }
        }
        .navigationTitle("出勤记录")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Toggle(
                        "显示数据点标记",
                        systemImage: shouldShowMarkers ? "eye" : "eye.slash",
                        isOn: $shouldShowMarkers
                    )

                    Section {
                        Text(metrics.unitPriceSummaryText)
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .accessibilityLabel("更多选项")
                }
            }
        }
    }

    private var emptyStateView: some View {
        ContentUnavailableView {
            Label("暂无出勤记录", systemImage: "calendar.badge.clock")
        } description: {
            Text("完成一次传分后，这里将按出勤日统计游玩曲目、消费与 Rating 变化")
        } actions: {
            if let onSwitchTab {
                Button("前往传分") {
                    onSwitchTab(.updater)
                }
                .buttonStyle(.borderedProminent)
                .tint(theme.primaryColor(for: colorScheme))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
    }
}

#Preview {
    NavigationStack {
        DeltaListView(user: CFQNUser())
    }
}
