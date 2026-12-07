//
//  ProfileDistributionCard.swift
//  chafenqi
//

import SwiftUI
import Charts

enum ProfileDistributionPalette {
    private static let rank: [UInt] = [0xF5A623, 0xF7C948, 0xA5D63F, 0x4CD98A, 0x2FB5C9, 0x4D8DF5, 0x5C6470]
    private static let maimaiStatus: [UInt] = [0xF5B82E, 0xF58220, 0x4CD98A, 0x2FB5C9, 0x4D8DF5]
    private static let chunithmStatus: [UInt] = [0xF5B82E, 0xF58220, 0x4CD98A, 0x4D8DF5, 0x5C6470]

    /// Neutral "未游玩" color: `systemGray5` vanishes on dark grouped backgrounds, so dark mode uses `systemGray3`.
    static let unplayed = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark ? .systemGray3 : .systemGray5
    })

    /// `colorKey` is `rank-3`, `status-1` or `unplayed` (see `ProfileDistribution.slices`).
    static func color(colorKey: String, game: ProfileGame) -> Color {
        if colorKey == ProfileDistribution.unplayedColorKey { return unplayed }
        let parts = colorKey.split(separator: "-")
        guard parts.count == 2, let index = Int(parts[1]) else { return Color(.systemGray3) }
        let palette: [UInt]
        if parts[0] == "rank" {
            palette = rank
        } else {
            palette = game == .maimai ? maimaiStatus : chunithmStatus
        }
        guard palette.indices.contains(index) else { return Color(.systemGray3) }
        return SongRGBColor(hex: palette[index]).swiftUIColor
    }
}

/// `成绩分布` group: scope menu in the header, segmented dimension switch, ring chart with a linked legend.
struct ProfileDistributionSection: View {
    let game: ProfileGame
    let rankCounts: [Int]
    let statusCounts: [Int]
    /// All charts in the catalogue; 0 hides the "全部常规谱面" scope.
    let totalCharts: Int

    @State private var scope: ProfileDistributionScope = .played
    @State private var dimension: ProfileDistributionDimension = .rank
    @State private var selected: String?
    @State private var angleValue: Double?
    @State private var cardWidth: CGFloat = 0

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var theme: SongGameTheme { game == .maimai ? .maimai : .chunithm }
    private var counts: [Int] { dimension == .rank ? rankCounts : statusCounts }
    private var playedTotal: Int { rankCounts.reduce(0, +) }

    private var slices: [ProfileDistributionSlice] {
        ProfileDistribution.slices(game: game, dimension: dimension, counts: counts, scope: scope, totalCharts: totalCharts)
    }

    var body: some View {
        Section {
            card
        } header: {
            header
        }
        .onChange(of: dimension) { _, _ in
            selected = ProfileDistribution.validSelection(selected, in: slices)
        }
        .onChange(of: scope) { _, _ in
            selected = ProfileDistribution.validSelection(selected, in: slices)
        }
        .onChange(of: angleValue) { _, value in
            guard let value else { return }
            selected = ProfileDistribution.selectionAfterAngleTap(value, current: selected, in: slices)
            angleValue = nil
        }
    }

    // MARK: Header

    private var header: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 2) {
                    Text("成绩分布")
                    scopeControl
                }
            } else {
                HStack {
                    Text("成绩分布")
                    Spacer()
                    scopeControl
                }
            }
        }
        .textCase(nil)
    }

    @ViewBuilder
    private var scopeControl: some View {
        if totalCharts > 0 {
            Menu {
                Picker("统计口径", selection: $scope) {
                    Text("已游玩谱面 · \(ProfileFormat.grouped(playedTotal))").tag(ProfileDistributionScope.played)
                    Text("全部常规谱面 · \(ProfileFormat.grouped(totalCharts))").tag(ProfileDistributionScope.all)
                }
            } label: {
                HStack(spacing: 4) {
                    Text(scope == .played ? "已游玩谱面" : "全部常规谱面")
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2.weight(.semibold))
                }
                .font(.subheadline)
                .foregroundStyle(theme.accessibleTextColor(for: colorScheme))
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
        } else {
            Text("已游玩谱面")
                .font(.subheadline)
        }
    }

    // MARK: Card

    private var card: some View {
        let stacksVertically = ProfileDistribution.stacksVertically(
            availableWidth: cardWidth,
            isAccessibilitySize: dynamicTypeSize.isAccessibilitySize
        )

        return VStack(alignment: .leading, spacing: 14) {
            Picker("统计维度", selection: $dimension) {
                Text("评级").tag(ProfileDistributionDimension.rank)
                Text("状态").tag(ProfileDistributionDimension.status)
            }
            .pickerStyle(.segmented)

            if stacksVertically {
                VStack(alignment: .leading, spacing: 16) {
                    ring(
                        diameter: dynamicTypeSize.isAccessibilitySize ? 196 : 156,
                        centerMaxWidth: dynamicTypeSize.isAccessibilitySize ? 124 : 96
                    )
                    .frame(maxWidth: .infinity)
                    legend
                }
            } else {
                HStack(alignment: .center, spacing: 12) {
                    ring(diameter: 136, centerMaxWidth: 92)
                    legend
                }
            }
        }
        .padding(.vertical, 6)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { newWidth in
            cardWidth = newWidth
        }
    }

    private func ring(diameter: CGFloat, centerMaxWidth: CGFloat) -> some View {
        let slices = slices
        let center = ProfileDistribution.center(slices: slices, selected: selected, scope: scope)
        return Chart(slices.filter { $0.count > 0 }) { slice in
            SectorMark(
                angle: .value("数量", slice.count),
                innerRadius: .ratio(0.66),
                angularInset: 1.5
            )
            .foregroundStyle(ProfileDistributionPalette.color(colorKey: slice.colorKey, game: game))
            .opacity(selected == nil || selected == slice.name ? 1 : 0.32)
        }
        .chartLegend(.hidden)
        .chartAngleSelection(value: $angleValue)
        .frame(width: diameter, height: diameter)
        .overlay {
            VStack(spacing: 1) {
                Text(center.primary)
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .contentTransition(reduceMotion ? .identity : .numericText())
                Text(center.secondary)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .lineLimit(2)
            .minimumScaleFactor(0.45)
            .frame(maxWidth: centerMaxWidth)
            .padding(.horizontal, 4)
            .allowsHitTesting(false)
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: selected)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("成绩分布环图")
        .accessibilityValue("\(center.primary)，\(center.secondary)")
    }

    private var legend: some View {
        VStack(spacing: 0) {
            ForEach(slices) { slice in
                let isSelected = selected == slice.name
                let interactive = ProfileDistribution.isLegendInteractive(slice)
                let accessibilityLabel = ProfileDistribution.legendAccessibilityLabel(for: slice)

                if interactive {
                    Button {
                        selected = ProfileDistribution.toggledSelection(current: selected, tappedSlice: slice)
                    } label: {
                        legendRow(slice: slice, isSelected: isSelected, interactive: true)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(accessibilityLabel)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                } else {
                    legendRow(slice: slice, isSelected: false, interactive: false)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(accessibilityLabel)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func legendRow(slice: ProfileDistributionSlice, isSelected: Bool, interactive: Bool) -> some View {
        let accent = theme.primaryColor(for: colorScheme)
        return Group {
            if dynamicTypeSize.isAccessibilitySize {
                HStack(alignment: .center, spacing: 10) {
                    RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                        .fill(accent)
                        .frame(width: 3, height: 24)
                        .opacity(isSelected ? 1 : 0)
                    Circle()
                        .fill(ProfileDistributionPalette.color(colorKey: slice.colorKey, game: game))
                        .frame(width: 10, height: 10)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(slice.name)
                            .font(.footnote.weight(isSelected ? .bold : .regular))
                            .foregroundStyle(.primary)
                        Text("\(ProfileFormat.grouped(slice.count)) 谱 · \(ProfileFormat.percent(slice.fraction))")
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
            } else {
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                        .fill(accent)
                        .frame(width: 3, height: 18)
                        .opacity(isSelected ? 1 : 0)
                    Circle()
                        .fill(ProfileDistributionPalette.color(colorKey: slice.colorKey, game: game))
                        .frame(width: 9, height: 9)
                    Text(slice.name)
                        .font(.footnote.weight(isSelected ? .bold : .regular))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .layoutPriority(2)
                    Spacer(minLength: 4)
                    // Count over percent: a 4-5 digit count no longer competes with the name for width.
                    VStack(alignment: .trailing, spacing: 0) {
                        Text(ProfileFormat.grouped(slice.count))
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(interactive ? .primary : .secondary)
                        Text(ProfileFormat.percent(slice.fraction))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .monospacedDigit()
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? 6 : 2)
        .frame(minHeight: dynamicTypeSize.isAccessibilitySize ? 44 : 36)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isSelected ? theme.softTintColor(for: colorScheme) : Color.clear)
        )
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(accent.opacity(0.45), lineWidth: 1)
            }
        }
        .contentShape(Rectangle())
    }
}
