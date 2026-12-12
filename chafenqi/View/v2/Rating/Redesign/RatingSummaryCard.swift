//
//  RatingSummaryCard.swift
//  chafenqi
//
//  Total rating, composition bar and the two column summary.
//

import SwiftUI

struct RatingSummaryCard: View {
    let data: RatingPageData
    let isBoost: Bool
    let onSelect: (RatingTab) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var totalSize = 42

    private var palette: RatingBarPalette { RatingBarPalette(isMaimai: data.isMaimai, colorScheme: colorScheme) }

    private var widths: RatingCompWidths {
        RatingAnalysisLogic.compBarWidths(
            oldSum: data.old.sum,
            newSum: data.new.sum,
            oldPotential: isBoost ? data.old.potential : 0,
            newPotential: isBoost ? data.new.potential : 0
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text("当前 Rating")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.secondary)
                Text(data.totalText)
                    .font(.system(size: totalSize, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                compositionBar
                    .padding(.top, 12)
                if isBoost {
                    legend
                        .padding(.top, 8)
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 14)

            Divider()

            HStack(spacing: 0) {
                column(tab: .old, group: data.old, dot: palette.old)
                Divider().padding(.vertical, 12)
                column(tab: .new, group: data.new, dot: palette.new)
            }
        }
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20, style: .continuous))
        .animation(reduceMotion ? nil : .smooth(duration: 0.5), value: isBoost)
    }

    // MARK: Composition bar

    private var compositionBar: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let parts = widths
            HStack(spacing: 0) {
                segment(parts.old, width: w, color: palette.old, gap: 0)
                segment(parts.oldPotential, width: w, color: palette.potential, gap: 2)
                segment(parts.new, width: w, color: palette.new, gap: 2)
                segment(parts.newPotential, width: w, color: palette.potential, gap: 2)
            }
            .frame(width: w, alignment: .leading)
        }
        .frame(height: 8)
        .background(Color(.tertiarySystemFill), in: .capsule)
        .clipShape(.capsule)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("旧曲与新曲的 Rating 构成")
        .accessibilityValue(isBoost ? "灰色为推分空间" : "")
    }

    private func segment(_ fraction: Double, width: CGFloat, color: Color, gap: CGFloat) -> some View {
        let total = max(width * fraction, 0)
        return Color.clear
            .frame(width: total, height: 8)
            .overlay(alignment: .trailing) {
                color.frame(width: max(total - (total > 0 ? gap : 0), 0))
            }
    }

    private var legend: some View {
        HStack(spacing: 12) {
            HStack(spacing: 5) {
                Circle().fill(palette.potential).frame(width: 8, height: 8)
                Text("推分空间")
            }
            Text("\(data.old.short) \(Text(verbatim: "+\(gainText(for: data.old))").bold().foregroundStyle(.green))")
            Text("\(data.new.short) \(Text(verbatim: "+\(gainText(for: data.new))").bold().foregroundStyle(.green))")
        }
        .font(.caption)
        .monospacedDigit()
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    private func gainText(for group: RatingGroup) -> String {
        if data.isMaimai { return String(Int(group.potential)) }
        return String(format: "%.2f", RatingAnalysisLogic.chunithmTotalContribution(group.potential))
    }

    // MARK: Columns

    private func column(tab: RatingTab, group: RatingGroup, dot: Color) -> some View {
        let count = group.rows.count
        return Button {
            onSelect(tab)
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Circle().fill(dot).frame(width: 8, height: 8)
                    Text(count < group.cap ? "\(group.name) · \(count)/\(group.cap)" : group.name)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Text(count == 0 ? "—" : columnValueText(group))
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .padding(.top, 4)
                Text(count == 0 ? "暂无成绩" : "地板 \(floorText(group))")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .padding(.top, 2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 13)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("查看\(group.name)")
    }

    private func columnValueText(_ group: RatingGroup) -> String {
        if data.isMaimai { return String(Int(group.sum)) }
        return String(format: "%.2f", RatingAnalysisLogic.columnAverage(group.rows.map(\.ratingValue)))
    }

    private func floorText(_ group: RatingGroup) -> String {
        group.rows.last?.ratingText ?? "—"
    }
}

private struct RatingBarPalette {
    let old: Color
    let new: Color
    let potential: Color

    init(isMaimai: Bool, colorScheme: ColorScheme) {
        let dark = colorScheme == .dark
        let hexes: (UInt, UInt) = switch (isMaimai, dark) {
        case (true, false): (0x2F7CF6, 0x0FA3B1)
        case (true, true): (0x4DA3FF, 0x38D9C8)
        case (false, false): (0xC98600, 0xD96432)
        case (false, true): (0xF5B82E, 0xFF8A5C)
        }
        old = SongRGBColor(hex: hexes.0).swiftUIColor
        new = SongRGBColor(hex: hexes.1).swiftUIColor
        potential = Color(.tertiaryLabel)
    }
}
