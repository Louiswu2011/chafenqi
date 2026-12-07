//
//  ProfileDistributionCard.swift
//  chafenqi
//

import SwiftUI
import Charts

enum ProfileDistributionPalette {
    private static let rank: [UInt] = [0xF5A623, 0xF7C948, 0xA5D63F, 0x4CD98A, 0x2FB5C9, 0x4D8DF5, 0x8E8E93]
    private static let maimaiStatus: [UInt] = [0xF5B82E, 0xF58220, 0x4CD98A, 0x2FB5C9, 0x4D8DF5]
    private static let chunithmStatus: [UInt] = [0xF5B82E, 0xF58220, 0x4CD98A, 0x4D8DF5, 0x5C6470]

    /// `colorKey` is `rank-3`, `status-1` or `unplayed` (see `ProfileDistribution.slices`).
    static func color(colorKey: String, game: ProfileGame) -> Color {
        if colorKey == ProfileDistribution.unplayedColorKey { return Color(.systemGray4) }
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

    @Environment(\.colorScheme) private var colorScheme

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
            guard let value, let slice = ProfileDistribution.slice(atAngleValue: value, in: slices) else { return }
            selected = slice.name
            angleValue = nil
        }
    }

    // MARK: Header

    private var header: some View {
        HStack {
            Text("成绩分布")
            Spacer()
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
                    .foregroundStyle(theme.primaryColor(for: colorScheme))
                    .frame(minHeight: 44)
                }
            } else {
                Text("已游玩谱面")
                    .font(.subheadline)
            }
        }
        .textCase(nil)
    }

    // MARK: Card

    private var card: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(dimension == .rank ? "评级分布" : "达成状态")
                    .font(.headline)
                Spacer()
                Picker("维度", selection: $dimension) {
                    Text("评级").tag(ProfileDistributionDimension.rank)
                    Text("状态").tag(ProfileDistributionDimension.status)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 140)
            }

            HStack(alignment: .top, spacing: 16) {
                ring
                legend
            }
        }
        .padding(.vertical, 6)
    }

    private var ring: some View {
        let slices = slices
        let center = ProfileDistribution.center(slices: slices, selected: selected, scope: scope)
        return Chart(slices.filter { $0.count > 0 }) { slice in
            SectorMark(
                angle: .value("数量", slice.count),
                innerRadius: .ratio(0.62),
                angularInset: 1.5
            )
            .foregroundStyle(ProfileDistributionPalette.color(colorKey: slice.colorKey, game: game))
            .opacity(selected == nil || selected == slice.name ? 1 : 0.32)
        }
        .chartLegend(.hidden)
        .chartAngleSelection(value: $angleValue)
        .frame(width: 132, height: 132)
        .overlay {
            VStack(spacing: 1) {
                Text(center.primary)
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text(center.secondary)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .lineLimit(2)
            .minimumScaleFactor(0.6)
            .frame(width: 80)
            .allowsHitTesting(false)
        }
        .animation(.easeOut(duration: 0.2), value: selected)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("成绩分布环图")
        .accessibilityValue("\(center.primary)，\(center.secondary)")
    }

    private var legend: some View {
        VStack(spacing: 0) {
            ForEach(slices) { slice in
                let isSelected = selected == slice.name
                Button {
                    selected = ProfileDistribution.toggledSelection(current: selected, tapped: slice.name)
                } label: {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(ProfileDistributionPalette.color(colorKey: slice.colorKey, game: game))
                            .frame(width: 9, height: 9)
                        Text(slice.name)
                            .font(.footnote.weight(isSelected ? .bold : .regular))
                            .foregroundStyle(.primary)
                        Spacer(minLength: 4)
                        Text(ProfileFormat.grouped(slice.count))
                            .font(.footnote.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                        Text(ProfileFormat.percent(slice.fraction))
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(minWidth: 44, alignment: .trailing)
                    }
                    .frame(minHeight: 30)
                    .contentShape(Rectangle())
                    .opacity(selected == nil || isSelected ? 1 : 0.5)
                }
                .buttonStyle(.borderless)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .frame(maxWidth: .infinity)
    }
}
