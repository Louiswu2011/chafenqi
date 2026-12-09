//
//  RatingDeltaChart.swift
//  chafenqi
//

import Charts
import SwiftUI

/// Native Swift Charts area/line trend chart for Rating snapshots (`D3`).
struct RatingDeltaChart: View {
    @Environment(\.colorScheme) private var colorScheme

    let series: [DeltaSessionItem]
    @Binding var selectedSessionID: Date?
    let isMaimai: Bool
    let showMarkers: Bool
    let theme: SongGameTheme

    @State private var rawSelectedIndex: Int?
    @State private var pinTracker = DeltaChartPinTracker<Int>()

    private struct IndexedPoint: Identifiable {
        let index: Int
        let item: DeltaSessionItem
        let rating: Double
        var id: Date { item.id }
    }

    private var indexedPoints: [IndexedPoint] {
        series.enumerated().compactMap { index, item in
            guard let rating = item.ratingValue else { return nil }
            return IndexedPoint(index: index, item: item, rating: rating)
        }
    }

    private var visibleAxisIndices: [Int] {
        Self.axisIndices(count: indexedPoints.count)
    }

    private var accentColor: Color {
        theme.primaryColor(for: colorScheme)
    }

    private var selectedIndex: Int? {
        guard let selectedSessionID else { return nil }
        return indexedPoints.first(where: { $0.item.id == selectedSessionID })?.index
    }

    var body: some View {
        let points = indexedPoints
        let yDomain = DeltaChartLogic.ratingYDomain(for: series, isMaimai: isMaimai)
        let xDomain: ClosedRange<Double> = points.count <= 1
            ? -0.5...0.5
            : 0.0...Double(max(points.count - 1, 1))

        Chart {
            if let selectedIndex {
                RuleMark(x: .value("选中", selectedIndex))
                    .foregroundStyle(accentColor.opacity(0.42))
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
            }

            if points.count >= 2 {
                ForEach(points) { point in
                    AreaMark(
                        x: .value("顺序", point.index),
                        yStart: .value("基线", yDomain.lowerBound),
                        yEnd: .value("Rating", point.rating)
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                accentColor.opacity(colorScheme == .dark ? 0.30 : 0.22),
                                accentColor.opacity(0.02)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    LineMark(
                        x: .value("顺序", point.index),
                        y: .value("Rating", point.rating)
                    )
                    .interpolationMethod(.catmullRom)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    .foregroundStyle(accentColor)
                }
            } else if let only = points.first {
                RuleMark(y: .value("单点基准", only.rating))
                    .foregroundStyle(accentColor.opacity(0.32))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }

            ForEach(points) { point in
                let isSelected = selectedSessionID == point.item.id
                if points.count == 1 || showMarkers || isSelected {
                    if isSelected {
                        PointMark(
                            x: .value("顺序", point.index),
                            y: .value("Rating", point.rating)
                        )
                        .symbolSize(120)
                        .foregroundStyle(accentColor.opacity(0.24))
                    }

                    PointMark(
                        x: .value("顺序", point.index),
                        y: .value("Rating", point.rating)
                    )
                    .symbolSize(isSelected ? 54 : (points.count == 1 ? 68 : 32))
                    .foregroundStyle(accentColor)
                }
            }
        }
        .chartXScale(domain: xDomain)
        .chartYScale(domain: yDomain)
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                    .foregroundStyle(Color(.separator).opacity(0.45))
                AxisValueLabel {
                    if let val = value.as(Double.self) {
                        Text(DeltaChartLogic.formatRatingAxisValue(val, isMaimai: isMaimai))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: visibleAxisIndices) { value in
                AxisValueLabel {
                    if let idx = value.as(Int.self), points.indices.contains(idx) {
                        let item = points[idx].item
                        Text("\(item.month)/\(item.day)")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .chartXSelection(value: $rawSelectedIndex)
        .onChange(of: rawSelectedIndex) { _, newValue in
            let currentPoints = indexedPoints
            pinTracker.handleRawSelectionChange(
                newValue,
                resolvedID: { idx in
                    guard !currentPoints.isEmpty else { return nil }
                    let clamped = min(max(idx, 0), currentPoints.count - 1)
                    return currentPoints[clamped].item.id
                },
                selectedSessionID: &selectedSessionID
            )
        }
        .onChange(of: series) { _, _ in
            rawSelectedIndex = nil
            pinTracker = DeltaChartPinTracker()
        }
    }

    private static func axisIndices(count: Int) -> [Int] {
        guard count > 0 else { return [] }
        if count <= 7 {
            return Array(0..<count)
        }
        let step = max(1, (count - 1) / 4)
        var indices: [Int] = []
        var cursor = 0
        while cursor < count - 1 {
            indices.append(cursor)
            cursor += step
        }
        if let last = indices.last, (count - 1 - last) < max(1, step / 2) {
            indices[indices.count - 1] = count - 1
        } else {
            indices.append(count - 1)
        }
        return indices
    }
}
