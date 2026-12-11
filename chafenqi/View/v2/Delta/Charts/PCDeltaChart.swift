//
//  PCDeltaChart.swift
//  chafenqi
//

import Charts
import SwiftUI

/// Native Swift Charts bar chart for per-attendance play count (`D2`).
struct PCDeltaChart: View {
    @Environment(\.colorScheme) private var colorScheme

    let series: [DeltaSessionItem]
    @Binding var selectedSessionID: Date?
    let showMarkers: Bool
    let theme: SongGameTheme

    private struct IndexedPoint: Identifiable {
        let index: Int
        let key: String
        let item: DeltaSessionItem
        var id: String { key }
    }

    private var indexedPoints: [IndexedPoint] {
        series.enumerated().map { index, item in
            IndexedPoint(index: index, key: item.dayKey, item: item)
        }
    }

    private var keyToItem: [String: DeltaSessionItem] {
        Dictionary(indexedPoints.map { ($0.key, $0.item) }, uniquingKeysWith: { first, _ in first })
    }

    private var visibleAxisKeys: [String] {
        Self.axisKeys(from: indexedPoints)
    }

    private var accentColor: Color {
        theme.primaryColor(for: colorScheme)
    }

    private var selectedKey: String? {
        guard let selectedSessionID else { return nil }
        return indexedPoints.first(where: { $0.item.id == selectedSessionID })?.key
    }

    var body: some View {
        let points = indexedPoints
        let yDomain = DeltaChartLogic.playCountYDomain(for: series)
        let averagePlays = DeltaChartLogic.averagePlayCount(for: series)
        let showValueAnnotations = showMarkers && series.count <= 12

        Chart {
            if series.count >= 2 {
                RuleMark(y: .value("日均", averagePlays))
                    .foregroundStyle(Color.secondary.opacity(0.45))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
            }

            ForEach(points) { point in
                let isSelected = selectedSessionID == point.item.id
                let barColor: AnyShapeStyle = if selectedSessionID == nil {
                    AnyShapeStyle(accentColor.opacity(0.92))
                } else if isSelected {
                    AnyShapeStyle(accentColor)
                } else {
                    AnyShapeStyle(accentColor.opacity(0.28))
                }

                BarMark(
                    x: .value("出勤", point.key),
                    y: .value("游玩曲数", point.item.playCount),
                    width: series.count == 1 ? .fixed(36) : .automatic
                )
                .foregroundStyle(barColor)
                .cornerRadius(series.count > 16 ? 3 : 5, style: .continuous)
                .annotation(position: .top, spacing: 3) {
                    if showValueAnnotations {
                        Text("\(point.item.playCount)")
                            .font(.system(size: 10, weight: .semibold).monospacedDigit())
                            .foregroundStyle(isSelected ? accentColor : .secondary)
                    }
                }
            }

            if let selectedKey {
                RuleMark(x: .value("选中", selectedKey))
                    .foregroundStyle(accentColor.opacity(0.42))
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
            }
        }
        .chartXScale(domain: DeltaChartLogic.xDomain(keys: points.map(\.key)))
        .chartYScale(domain: yDomain)
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                    .foregroundStyle(Color(.separator).opacity(0.45))
                AxisValueLabel {
                    if let count = value.as(Int.self) {
                        Text("\(count)")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: visibleAxisKeys) { value in
                AxisValueLabel {
                    if let key = value.as(String.self), let item = keyToItem[key] {
                        Text("\(item.month)/\(item.day)")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .chartOverlay { proxy in
            DeltaChartScrubOverlay(
                proxy: proxy,
                keys: points.map(\.key),
                currentKey: selectedKey
            ) { key in
                selectedSessionID = key.flatMap { keyToItem[$0]?.id }
            }
        }
        .sensoryFeedback(.selection, trigger: selectedSessionID)
    }

    private static func axisKeys(from points: [IndexedPoint]) -> [String] {
        guard !points.isEmpty else { return [] }
        if points.count <= 7 {
            return points.map(\.key)
        }
        let step = max(1, (points.count - 1) / 4)
        var indices: [Int] = []
        var cursor = 0
        while cursor < points.count - 1 {
            indices.append(cursor)
            cursor += step
        }
        if let last = indices.last, (points.count - 1 - last) < max(1, step / 2) {
            indices[indices.count - 1] = points.count - 1
        } else {
            indices.append(points.count - 1)
        }
        return indices.map { points[$0].key }
    }
}

/// Tap toggles a day; long-press (0.2s) then drag scrubs across days.
/// Gesture combination (verified in the simulator): `tap.exclusively(before: scrub)` keeps tap and
/// long-press-drag working while a vertical swipe still scrolls the page. Every variant that lets
/// the long-press sequence claim the touch first (scrub alone, `scrub.exclusively(before: tap)`,
/// `simultaneously`) blocked page scrolling or tap, so do not reorder.
struct DeltaChartScrubOverlay: View {
    let proxy: ChartProxy
    let keys: [String]
    let currentKey: String?
    let onSelect: (String?) -> Void

    var body: some View {
        GeometryReader { geo in
            let plot = proxy.plotFrame.map { geo[$0] } ?? geo.frame(in: .local)
            Color.clear
                .contentShape(.rect)
                .gesture(gesture(plot: plot))
        }
    }

    private func gesture(plot: CGRect) -> some Gesture {
        let tap = SpatialTapGesture().onEnded { value in
            let hit = proxy.value(atX: value.location.x - plot.minX, as: String.self)
            onSelect(DeltaChartLogic.toggledSelection(current: currentKey, tapped: hit, validKeys: Set(keys)))
        }
        let scrub = LongPressGesture(minimumDuration: 0.2)
            .sequenced(before: DragGesture(minimumDistance: 0))
            .onChanged { value in
                guard case .second(true, let drag?) = value else { return }
                let x = drag.location.x - plot.minX
                let hit = proxy.value(atX: x, as: String.self)
                if let key = DeltaChartLogic.dragSelection(
                    tapped: hit,
                    keys: keys,
                    locationX: x,
                    plotMinX: 0,
                    plotMaxX: plot.width
                ), key != currentKey {
                    onSelect(key)
                }
            }
        return tap.exclusively(before: scrub)
    }
}
