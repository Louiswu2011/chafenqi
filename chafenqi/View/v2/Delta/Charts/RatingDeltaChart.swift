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

    private struct IndexedPoint: Identifiable {
        let index: Int
        let item: DeltaSessionItem
        let rating: Double
        let key: String
        var id: Date { item.id }
    }

    private var indexedPoints: [IndexedPoint] {
        series.enumerated().compactMap { index, item in
            guard let rating = item.ratingValue else { return nil }
            return IndexedPoint(index: index, item: item, rating: rating, key: item.dayKey)
        }
    }

    private var visibleAxisKeys: [String] {
        let points = indexedPoints
        return Self.axisIndices(count: points.count).map { points[$0].key }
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
        let yDomain = DeltaChartLogic.ratingYDomain(for: series, isMaimai: isMaimai)

        Chart {
            if let selectedKey {
                RuleMark(x: .value("选中", selectedKey))
                    .foregroundStyle(accentColor.opacity(0.42))
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
            }

            if points.count >= 2 {
                ForEach(points) { point in
                    AreaMark(
                        x: .value("日期", point.key),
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
                        x: .value("日期", point.key),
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
                            x: .value("日期", point.key),
                            y: .value("Rating", point.rating)
                        )
                        .symbolSize(120)
                        .foregroundStyle(accentColor.opacity(0.24))
                    }

                    PointMark(
                        x: .value("日期", point.key),
                        y: .value("Rating", point.rating)
                    )
                    .symbolSize(isSelected ? 54 : (points.count == 1 ? 68 : 32))
                    .foregroundStyle(accentColor)
                }
            }
        }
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
            AxisMarks(values: visibleAxisKeys) { value in
                AxisValueLabel {
                    if let key = value.as(String.self), let item = points.first(where: { $0.key == key })?.item {
                        Text("\(item.month)/\(item.day)")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .chartGesture { proxy in
            SpatialTapGesture().onEnded { value in
                let tapped = proxy.value(atX: value.location.x, as: String.self)
                let current = indexedPoints
                let next = DeltaChartLogic.toggledSelection(
                    current: selectedKey,
                    tapped: tapped,
                    validKeys: Set(current.map(\.key))
                )
                selectedSessionID = next.flatMap { key in current.first(where: { $0.key == key })?.item.id }
            }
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
