//
//  SongScoreTrendChartView.swift
//  chafenqi
//

import SwiftUI
import Charts

struct SongScoreTrendChartView: View {
    @Environment(\.colorScheme) private var colorScheme

    let points: [SongScoreTrendPoint]
    let theme: SongGameTheme
    let isMaimai: Bool
    var interactive: Bool = false

    @State private var selectedIndex: Int?
    @State private var animatedIndex: Int?

    private var accentColor: Color {
        theme.primaryColor(for: colorScheme)
    }

    private var chartHeight: CGFloat {
        interactive ? 190 : 136
    }

    private var selectedPoint: SongScoreTrendPoint? {
        guard interactive, let animatedIndex, points.indices.contains(animatedIndex) else {
            return nil
        }
        return points[animatedIndex]
    }

    private var yDomain: ClosedRange<Double> {
        let scores = points.map(\.score)
        guard let minVal = scores.min(), let maxVal = scores.max() else {
            return isMaimai ? 95.0...101.0 : 950_000...1_010_000
        }
        let span = maxVal - minVal
        let minPadding = isMaimai ? max(0.08, span * 0.25) : max(800.0, span * 0.25)
        let upperCap = isMaimai ? 101.0 : 1_010_000.0
        let lowerFloor = isMaimai ? 0.0 : 0.0
        let lower = max(lowerFloor, minVal - minPadding)
        let upper = min(upperCap, maxVal + minPadding * 0.65)
        if upper <= lower {
            return lower...(lower + (isMaimai ? 0.5 : 2000))
        }
        return lower...upper
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if points.isEmpty {
                ContentUnavailableView {
                    Label("暂无成绩曲线", systemImage: "chart.xyaxis.line")
                } description: {
                    Text("游玩该难度并传分后即可生成趋势图")
                }
                .frame(height: chartHeight)
            } else if points.count == 1, let single = points.first {
                singlePointChart(point: single)
            } else {
                multiPointChart
            }
        }
    }

    @ViewBuilder
    private func singlePointChart(point: SongScoreTrendPoint) -> some View {
        VStack(spacing: 6) {
            Chart {
                PointMark(
                    x: .value("日期", point.date),
                    y: .value("成绩", point.score)
                )
                .symbolSize(64)
                .foregroundStyle(accentColor)
                .annotation(position: .top) {
                    Text(formattedScore(point.score))
                        .font(.caption.weight(.bold).monospacedDigit())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(.ultraThinMaterial, in: Capsule())
                }
            }
            .chartYScale(domain: yDomain)
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                        .foregroundStyle(Color(.separator))
                    if let yVal = value.as(Double.self) {
                        AxisValueLabel {
                            Text(formattedAxisScore(yVal))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .chartXAxis(.hidden)
            .frame(height: chartHeight - 22)

            Text("仅 1 次记录（\(formattedShortDate(point.date))），继续游玩后将绘制成绩曲线")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var multiPointChart: some View {
        Chart {
            ForEach(points) { point in
                AreaMark(
                    x: .value("局次", point.id),
                    yStart: .value("基线", yDomain.lowerBound),
                    yEnd: .value("成绩", point.score)
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(
                    LinearGradient(
                        colors: [accentColor.opacity(0.26), accentColor.opacity(0.02)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                LineMark(
                    x: .value("局次", point.id),
                    y: .value("成绩", point.score)
                )
                .interpolationMethod(.catmullRom)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                .foregroundStyle(accentColor)

                PointMark(
                    x: .value("局次", point.id),
                    y: .value("成绩", point.score)
                )
                .symbolSize(selectedPoint?.id == point.id ? 64 : (points.count <= 14 ? 32 : 16))
                .foregroundStyle(
                    selectedPoint?.id == point.id ? accentColor : accentColor.opacity(0.82)
                )
            }

            if let selected = selectedPoint {
                RuleMark(x: .value("局次", selected.id))
                    .lineStyle(StrokeStyle(lineWidth: 1.4, dash: [4, 3]))
                    .foregroundStyle(accentColor.opacity(0.75))
                    .annotation(
                        position: .top,
                        spacing: 6,
                        overflowResolution: .init(x: .fit(to: .chart), y: .disabled)
                    ) {
                        selectionCallout(for: selected)
                            .transition(.opacity.combined(with: .scale(scale: 0.92)))
                    }

                PointMark(
                    x: .value("局次", selected.id),
                    y: .value("成绩", selected.score)
                )
                .symbolSize(150)
                .foregroundStyle(accentColor.opacity(0.22))
            }
        }
        .chartYScale(domain: yDomain)
        .chartXScale(domain: 0...(max(1, points.count - 1)))
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: interactive ? 4 : 3)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                    .foregroundStyle(Color(.separator))
                if let yVal = value.as(Double.self) {
                    AxisValueLabel {
                        Text(formattedAxisScore(yVal))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .chartXAxis {
            if interactive {
                AxisMarks(values: axisIndices) { value in
                    if let idx = value.as(Int.self), points.indices.contains(idx) {
                        AxisValueLabel {
                            Text(formattedShortDate(points[idx].date))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            } else {
                AxisMarks(values: [0, points.count - 1]) { value in
                    if let idx = value.as(Int.self), points.indices.contains(idx) {
                        AxisValueLabel {
                            Text(formattedShortDate(points[idx].date))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .if(interactive) { chart in
            chart
                .chartXSelection(value: $selectedIndex)
                .onChange(of: selectedIndex) { _, newValue in
                    withAnimation(.interactiveSpring(response: 0.22, dampingFraction: 0.86)) {
                        animatedIndex = newValue
                    }
                }
                .sensoryFeedback(.selection, trigger: selectedIndex)
        }
        .animation(.interactiveSpring(response: 0.22, dampingFraction: 0.86), value: animatedIndex)
        .frame(height: chartHeight)
    }

    private var axisIndices: [Int] {
        guard points.count > 1 else { return [0] }
        if points.count <= 4 {
            return Array(points.indices)
        }
        let mid = (points.count - 1) / 2
        return [0, mid, points.count - 1]
    }

    @ViewBuilder
    private func selectionCallout(for point: SongScoreTrendPoint) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(formattedFullDate(point.date))
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
                .contentTransition(.numericText())
            HStack(spacing: 6) {
                Text(formattedScore(point.score))
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(.primary)
                    .contentTransition(.numericText())
                SongGradeBadge(grade: point.grade)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color(.separator).opacity(0.5), lineWidth: 0.5)
        )
        .shadow(color: Color.black.opacity(0.12), radius: 6, y: 2)
    }

    private func formattedScore(_ score: Double) -> String {
        if isMaimai {
            return SongDetailLogic.formatMaimaiScore(score)
        }
        return SongDetailLogic.formatChunithmScore(Int(score.rounded()))
    }

    private func formattedAxisScore(_ score: Double) -> String {
        if isMaimai {
            return String(format: "%.2f%%", score)
        }
        if score >= 1_000_000 {
            return String(format: "%.1fk", score / 1000.0)
        }
        return String(format: "%.0f", score)
    }

    private static let shortDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "MM/dd"
        return formatter
    }()

    private static let fullDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yy/MM/dd HH:mm"
        return formatter
    }()

    private func formattedShortDate(_ date: Date) -> String {
        Self.shortDateFormatter.string(from: date)
    }

    private func formattedFullDate(_ date: Date) -> String {
        Self.fullDateFormatter.string(from: date)
    }
}
