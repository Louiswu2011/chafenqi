//
//  DeltaShortLook.swift
//  chafenqi
//
//  Interactive daily attendance card (H6) with 2x2 metrics grid and 7-session mini bars.
//

import SwiftUI

struct DeltaShortLook: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ObservedObject var user: CFQNUser
    let items: [HomeDeltaDayItem]
    let isMaimai: Bool
    var allSessions: [DeltaSessionItem] = []

    @State private var selectedIndex: Int = 0
    @State private var didInitializeSelection = false

    private var theme: SongGameTheme {
        SongGameTheme(isMaimai: isMaimai)
    }

    private var clampedIndex: Int {
        guard !items.isEmpty else { return 0 }
        let idx = didInitializeSelection
            ? selectedIndex
            : HomeDeltaCardLogic.defaultSelectedIndex(for: items)
        return min(max(idx, 0), items.count - 1)
    }

    var body: some View {
        let currentIdx = clampedIndex
        let selected = items[currentIdx]
        let maxPlayCount = items.map(\.playCount).max() ?? 0

        VStack(alignment: .leading, spacing: 0) {
            DeltaShortLookHeader(
                user: user,
                item: selected,
                theme: theme,
                allSessions: allSessions
            )
            .padding(EdgeInsets(top: 13, leading: 14, bottom: 11, trailing: 14))

            Color(.separator)
                .frame(height: 0.5)

            DeltaMetricsGrid(
                item: selected,
                isMaimai: isMaimai
            )

            Color(.separator)
                .frame(height: 0.5)

            DeltaTrendBarSection(
                items: items,
                selectedIndex: currentIdx,
                maxPlayCount: maxPlayCount,
                selectedSummary: "\(selected.dateText) · \(selected.playCountText)",
                accentColor: theme.primaryColor(for: colorScheme),
                onSelectIndex: { index in
                    didInitializeSelection = true
                    selectedIndex = index
                }
            )
            .padding(EdgeInsets(top: 10, leading: 14, bottom: 12, trailing: 14))
            .sensoryFeedback(.selection, trigger: currentIdx)
            .animation(reduceMotion ? nil : .snappy(duration: 0.16), value: currentIdx)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color(.secondarySystemGroupedBackground),
            in: .rect(cornerRadius: 20, style: .continuous)
        )
        .onAppear {
            resetSelectionToLatest()
        }
        .onChange(of: isMaimai) { _, _ in
            resetSelectionToLatest()
        }
        .onChange(of: items.count) { _, _ in
            resetSelectionToLatest()
        }
    }

    private func resetSelectionToLatest() {
        selectedIndex = HomeDeltaCardLogic.defaultSelectedIndex(for: items)
        didInitializeSelection = true
    }
}

private struct DeltaShortLookHeader: View {
    @Environment(\.colorScheme) private var colorScheme

    @ObservedObject var user: CFQNUser
    let item: HomeDeltaDayItem
    let theme: SongGameTheme
    var allSessions: [DeltaSessionItem] = []

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            Text(item.dateText)
                .font(.subheadline.weight(.bold).monospacedDigit())
                .foregroundStyle(.primary)
                .contentTransition(.numericText())

            Text(item.deltaText)
                .font(.caption2.weight(.bold).monospacedDigit())
                .foregroundStyle(deltaForeground)
                .padding(.horizontal, 7)
                .padding(.vertical, 2.5)
                .background(deltaBackground, in: Capsule())
                .contentTransition(.numericText())

            Spacer(minLength: 8)

            NavigationLink {
                detailDestination
            } label: {
                HStack(spacing: 3) {
                    Text("详情")
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(theme.primaryColor(for: colorScheme))
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private var detailDestination: some View {
        let targetDate: Date = switch item.source {
        case .maimai(let record): record.date
        case .chunithm(let record): record.date
        }
        if let sessionIndex = allSessions.firstIndex(where: { Calendar.current.isDate($0.date, inSameDayAs: targetDate) }) {
            DeltaDetailView(user: user, sessions: allSessions, initialIndex: sessionIndex)
        } else {
            switch item.source {
            case .maimai(let record):
                DeltaDetailView(user: user, dateString: item.dateText, maiLog: record)
            case .chunithm(let record):
                DeltaDetailView(user: user, dateString: item.dateText, chuLog: record)
            }
        }
    }

    private var deltaForeground: Color {
        switch item.deltaTrend {
        case .up:
            return colorScheme == .dark
                ? Color(red: 76.0 / 255.0, green: 217.0 / 255.0, blue: 138.0 / 255.0)
                : Color(red: 30.0 / 255.0, green: 158.0 / 255.0, blue: 90.0 / 255.0)
        case .down:
            return colorScheme == .dark
                ? Color(red: 1.0, green: 105.0 / 255.0, blue: 97.0 / 255.0)
                : Color(red: 217.0 / 255.0, green: 45.0 / 255.0, blue: 32.0 / 255.0)
        case .flat:
            return .secondary
        }
    }

    private var deltaBackground: Color {
        switch item.deltaTrend {
        case .up:
            return colorScheme == .dark
                ? Color(red: 76.0 / 255.0, green: 217.0 / 255.0, blue: 138.0 / 255.0).opacity(0.20)
                : Color(red: 30.0 / 255.0, green: 158.0 / 255.0, blue: 90.0 / 255.0).opacity(0.14)
        case .down:
            return colorScheme == .dark
                ? Color(red: 1.0, green: 105.0 / 255.0, blue: 97.0 / 255.0).opacity(0.20)
                : Color(red: 217.0 / 255.0, green: 45.0 / 255.0, blue: 32.0 / 255.0).opacity(0.12)
        case .flat:
            return Color(.tertiarySystemFill)
        }
    }
}

private struct DeltaMetricsGrid: View {
    let item: HomeDeltaDayItem
    let isMaimai: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                DeltaMetricCell(title: "游玩曲目", value: item.playCountText)
                Color(.separator)
                    .frame(width: 0.5)
                DeltaMetricCell(title: "出勤时长", value: item.durationText)
            }
            .fixedSize(horizontal: false, vertical: true)

            Color(.separator)
                .frame(height: 0.5)

            HStack(spacing: 0) {
                DeltaMetricCell(
                    title: isMaimai ? "平均达成率" : "平均分数",
                    value: item.averageScoreText
                )
                Color(.separator)
                    .frame(width: 0.5)
                DeltaMetricCell(title: "估算花费", value: item.estimatedCostText)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct DeltaMetricCell: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Text(value)
                .font(.system(size: 18, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(.primary)
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }
}

private struct DeltaTrendBarSection: View {
    let items: [HomeDeltaDayItem]
    let selectedIndex: Int
    let maxPlayCount: Int
    let selectedSummary: String
    let accentColor: Color
    let onSelectIndex: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("近 7 次出勤")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                Spacer(minLength: 8)

                Text(selectedSummary)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }

            HStack(alignment: .bottom, spacing: 8) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    let isSelected = index == selectedIndex
                    let ratio = HomeDeltaCardLogic.normalizedBarRatio(
                        playCount: item.playCount,
                        maxPlayCount: maxPlayCount
                    )

                    Button {
                        onSelectIndex(index)
                    } label: {
                        VStack(spacing: 5) {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(isSelected ? accentColor : accentColor.opacity(0.28))
                                .frame(height: max(8, CGFloat(ratio) * 30))
                                .frame(maxWidth: .infinity)

                            Text(item.shortDayText)
                                .font(.caption2.weight(isSelected ? .bold : .regular).monospacedDigit())
                                .foregroundStyle(isSelected ? accentColor : .secondary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 46, alignment: .bottom)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

#Preview {
    NavigationStack {
        DeltaShortLook(
            user: CFQNUser(),
            items: [
                HomeDeltaDayItem(
                    id: Date(),
                    dateText: "12月4日",
                    shortDayText: "4日",
                    deltaText: "+18",
                    deltaTrend: .up,
                    playCount: 18,
                    playCountText: "18 曲",
                    durationText: "1h 12m",
                    averageScoreText: "99.84%",
                    estimatedCostText: "¥18",
                    source: .maimai(.init())
                )
            ],
            isMaimai: true
        )
        .padding()
        .background(Color(.systemGroupedBackground))
    }
}
