//
//  DeltaTrendChartCard.swift
//  chafenqi
//

import SwiftUI

/// Combined D2 (Play Count) and D3 (Rating Trend) interactive card with range pills and tap-to-pin readout.
struct DeltaTrendChartCard: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ObservedObject var user: CFQNUser
    let allSessions: [DeltaSessionItem]
    let isMaimai: Bool
    let theme: SongGameTheme
    let showMarkers: Bool

    @State private var chartKind: DeltaChartKind = .playCount
    @State private var rangePreset: DeltaChartRangePreset = .recent7
    @State private var customStart: Date
    @State private var customEnd: Date
    @State private var selectedSessionID: Date?

    init(
        user: CFQNUser,
        allSessions: [DeltaSessionItem],
        isMaimai: Bool,
        theme: SongGameTheme,
        showMarkers: Bool
    ) {
        self.user = user
        self.allSessions = allSessions
        self.isMaimai = isMaimai
        self.theme = theme
        self.showMarkers = showMarkers
        let bounds = DeltaChartLogic.defaultCustomDateBounds(for: allSessions)
        _customStart = State(initialValue: bounds.start)
        _customEnd = State(initialValue: bounds.end)
    }

    private var activeRange: DeltaChartRange {
        switch rangePreset {
        case .recent7: return .recent7
        case .recent14: return .recent14
        case .all: return .all
        case .custom: return .custom(start: customStart, end: customEnd)
        }
    }

    private var filteredSessions: [DeltaSessionItem] {
        DeltaChartLogic.filteredSessions(from: allSessions, range: activeRange)
    }

    private var activeSeries: [DeltaSessionItem] {
        DeltaChartLogic.activeSeries(from: filteredSessions, chartKind: chartKind)
    }

    private var readout: DeltaChartReadout {
        DeltaChartLogic.readout(
            chartKind: chartKind,
            range: activeRange,
            filteredSessions: filteredSessions,
            selectedSessionID: selectedSessionID,
            isMaimai: isMaimai
        )
    }

    private var accentColor: Color {
        theme.primaryColor(for: colorScheme)
    }

    var body: some View {
        let currentFiltered = filteredSessions
        let currentSeries = activeSeries
        let currentReadout = readout

        VStack(alignment: .leading, spacing: 12) {
            Picker("图表类型", selection: $chartKind) {
                ForEach(DeltaChartKind.allCases, id: \.self) { kind in
                    Text(kind.title).tag(kind)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            rangePillsRow

            if rangePreset == .custom {
                customDateRangeRow
            }

            readoutSection(currentReadout)

            chartArea(series: currentSeries, emptySubtitle: currentReadout.subtitleText)
                .frame(height: 196)

            footerRow(currentReadout)
        }
        .padding(16)
        .background(
            Color(.secondarySystemGroupedBackground),
            in: .rect(cornerRadius: 20, style: .continuous)
        )
        .sensoryFeedback(.selection, trigger: selectedSessionID)
        .sensoryFeedback(.selection, trigger: chartKind)
        .sensoryFeedback(.selection, trigger: rangePreset)
        .onChange(of: isMaimai) { _, _ in
            resetBoundsAndSelection()
        }
        .onChange(of: allSessions.count) { _, _ in
            let validIDs = Set(currentFiltered.map(\.id))
            if let selectedSessionID, !validIDs.contains(selectedSessionID) {
                self.selectedSessionID = nil
            }
        }
        .onChange(of: rangePreset) { _, newPreset in
            if newPreset == .custom {
                let bounds = DeltaChartLogic.defaultCustomDateBounds(for: allSessions)
                customStart = bounds.start
                customEnd = bounds.end
            }
            selectedSessionID = nil
        }
        .onChange(of: customStart) { _, _ in
            if let selectedSessionID, !currentSeries.contains(where: { $0.id == selectedSessionID }) {
                self.selectedSessionID = nil
            }
        }
        .onChange(of: customEnd) { _, _ in
            if let selectedSessionID, !currentSeries.contains(where: { $0.id == selectedSessionID }) {
                self.selectedSessionID = nil
            }
        }
        .onChange(of: chartKind) { _, _ in
            if let selectedSessionID, !currentSeries.contains(where: { $0.id == selectedSessionID }) {
                self.selectedSessionID = nil
            }
        }
    }

    private var rangePillsRow: some View {
        HStack(spacing: 8) {
            ForEach(DeltaChartRangePreset.allCases, id: \.self) { preset in
                let isSelected = rangePreset == preset
                Button {
                    if reduceMotion {
                        rangePreset = preset
                    } else {
                        withAnimation(.snappy(duration: 0.22)) {
                            rangePreset = preset
                        }
                    }
                } label: {
                    Text(preset.title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(isSelected ? theme.primaryButtonForegroundColor(for: colorScheme) : .secondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            isSelected ? accentColor : Color(.tertiarySystemFill),
                            in: Capsule()
                        )
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
    }

    private var customDateRangeRow: some View {
        HStack(spacing: 8) {
            DatePicker(
                "开始日期",
                selection: $customStart,
                displayedComponents: .date
            )
            .labelsHidden()
            .datePickerStyle(.compact)
            .tint(accentColor)
            .accessibilityLabel("开始日期")

            Text("→")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            DatePicker(
                "截止日期",
                selection: $customEnd,
                displayedComponents: .date
            )
            .labelsHidden()
            .datePickerStyle(.compact)
            .tint(accentColor)
            .accessibilityLabel("截止日期")

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Color(.tertiarySystemFill).opacity(0.45),
            in: .rect(cornerRadius: 12, style: .continuous)
        )
    }

    private func readoutSection(_ readout: DeltaChartReadout) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(readout.primaryText)
                    .font(.system(size: 22, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.primary)
                    .contentTransition(.numericText())
                    .lineLimit(1)

                if let deltaText = readout.deltaText, let trend = readout.deltaTrend {
                    DeltaTrendPill(text: deltaText, trend: trend)
                }

                Spacer(minLength: 0)
            }

            HStack(spacing: 8) {
                Text(readout.subtitleText)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Spacer(minLength: 8)

                if let jumpSession = readout.jumpSession,
                   let sessionIndex = allSessions.firstIndex(where: { $0.id == jumpSession.id }) {
                    NavigationLink {
                        DeltaDetailView(
                            user: user,
                            sessions: allSessions,
                            initialIndex: sessionIndex
                        )
                    } label: {
                        HStack(spacing: 2) {
                            Text("查看当日")
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.semibold))
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(accentColor)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func chartArea(series: [DeltaSessionItem], emptySubtitle: String) -> some View {
        if series.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "chart.xyaxis.line")
                    .font(.title2)
                    .foregroundStyle(.tertiary)
                Text(emptySubtitle)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                Color(.tertiarySystemFill).opacity(0.28),
                in: .rect(cornerRadius: 12, style: .continuous)
            )
        } else {
            switch chartKind {
            case .playCount:
                PCDeltaChart(
                    series: series,
                    selectedSessionID: $selectedSessionID,
                    showMarkers: showMarkers,
                    theme: theme
                )
            case .rating:
                RatingDeltaChart(
                    series: series,
                    selectedSessionID: $selectedSessionID,
                    isMaimai: isMaimai,
                    showMarkers: showMarkers,
                    theme: theme
                )
            }
        }
    }

    private func footerRow(_ readout: DeltaChartReadout) -> some View {
        HStack {
            Spacer(minLength: 0)

            if readout.showsUnpinButton {
                Button {
                    selectedSessionID = nil
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.caption2)
                        Text("取消选中")
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(accentColor)
                }
                .buttonStyle(.plain)
            } else if let hint = readout.footerHintText {
                Text(hint)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(minHeight: 16)
    }

    private func resetBoundsAndSelection() {
        selectedSessionID = nil
        let bounds = DeltaChartLogic.defaultCustomDateBounds(for: allSessions)
        customStart = bounds.start
        customEnd = bounds.end
    }
}
