//
//  DeltaOverviewCard.swift
//  chafenqi
//

import SwiftUI

/// Reusable semantic delta capsule shared across D1, D2/D3, calendar, and D4.
struct DeltaTrendPill: View {
    @Environment(\.colorScheme) private var colorScheme

    let text: String
    let trend: HomeDeltaTrend
    var compact: Bool = false

    var body: some View {
        Text(text)
            .font((compact ? Font.system(size: 10.5, weight: .bold) : Font.caption2.weight(.bold)).monospacedDigit())
            .foregroundStyle(DeltaSemanticPalette.foregroundColor(for: trend, colorScheme: colorScheme))
            .padding(.horizontal, compact ? 6.5 : 8)
            .padding(.vertical, compact ? 2 : 3)
            .background(
                DeltaSemanticPalette.backgroundColor(for: trend, colorScheme: colorScheme),
                in: Capsule()
            )
            .lineLimit(1)
            .fixedSize()
            .contentTransition(.numericText())
    }
}

/// D1 top 3+2 KPI overview card.
struct DeltaOverviewCard: View {
    @Environment(\.colorScheme) private var colorScheme

    let metrics: DeltaOverviewMetrics

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                kpiCell(title: "出勤天数", value: "\(metrics.attendanceDays)", unit: "天")

                Color(.separator)
                    .frame(width: 0.5)
                    .padding(.vertical, 14)

                kpiCell(title: "累计曲目", value: "\(metrics.totalPlayCount)", unit: "曲")

                Color(.separator)
                    .frame(width: 0.5)
                    .padding(.vertical, 14)

                kpiCell(title: "估算花费", value: metrics.totalEstimatedCostText, unit: nil)
            }
            .fixedSize(horizontal: false, vertical: true)

            Color(.separator)
                .frame(height: 0.5)

            HStack(spacing: 0) {
                footerCell(
                    title: "日均游玩",
                    value: metrics.dailyAveragePlaysText,
                    valueColor: .primary
                )

                Color(.separator)
                    .frame(width: 0.5)
                    .padding(.vertical, 8)

                footerCell(
                    title: "平均涨幅",
                    value: metrics.recentAverageRatingGrowthText,
                    valueColor: DeltaSemanticPalette.foregroundColor(
                        for: metrics.recentAverageRatingGrowthTrend,
                        colorScheme: colorScheme
                    )
                )
            }
            .fixedSize(horizontal: false, vertical: true)
            .background(Color(.tertiarySystemFill).opacity(0.32))
        }
        .background(
            Color(.secondarySystemGroupedBackground),
            in: .rect(cornerRadius: 20, style: .continuous)
        )
        .clipShape(.rect(cornerRadius: 20, style: .continuous))
    }

    private func kpiCell(title: String, value: String, unit: String?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.system(size: 21, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.primary)
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                if let unit {
                    Text(unit)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 14)
    }

    private func footerCell(title: String, value: String, valueColor: Color) -> some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Spacer(minLength: 4)

            Text(value)
                .font(.footnote.weight(.bold).monospacedDigit())
                .foregroundStyle(valueColor)
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

#Preview {
    DeltaOverviewCard(
        metrics: DeltaOverviewMetrics(
            attendanceDays: 14,
            totalPlayCount: 216,
            totalEstimatedCostText: "¥216",
            dailyAveragePlays: 15.4,
            dailyAveragePlaysText: "15.4 曲",
            recentAverageRatingGrowth: 16.7,
            recentAverageRatingGrowthText: "+16.7/次",
            recentAverageRatingGrowthTrend: .up,
            unitPriceText: "¥1.0/曲",
            unitPriceSummaryText: "单曲金额 ¥1.0/曲"
        )
    )
    .padding()
    .background(Color(.systemGroupedBackground))
}
