//
//  SongStatsView.swift
//  chafenqi
//

import SwiftUI
import Charts

struct SongStatView: View {
    var presentation: SongStatsLoadPresentation

    var maiStat: CFQMusicStat?
    var chuStat: CFQMusicStat?

    var maiEntry: UserMaimaiBestScoreEntry? = nil
    var chuEntry: UserChunithmRecentScoreEntry? = nil
    var chuBestEntry: UserChunithmBestScoreEntry? = nil

    var chuSong: ChunithmMusicData?
    var maiSong: MaimaiSongData?
    var diff: Int
    var onRetry: () -> Void = {}

    var body: some View {
        Group {
            if presentation == .failed {
                SongStatsLoadFailedView(onRetry: onRetry)
            } else if presentation == .fullPageLoading {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("加载谱面分析中…")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let stat = chuStat, let song = chuSong {
                ChunithmSongStatView(
                    song: song,
                    stat: stat,
                    scoreEntry: chuEntry,
                    bestEntry: chuBestEntry,
                    diff: diff
                )
            } else if let stat = maiStat, let song = maiSong {
                MaimaiSongStatView(
                    song: song,
                    stat: stat,
                    bestEntry: maiEntry,
                    diff: diff
                )
            } else {
                ContentUnavailableView(
                    "暂无谱面统计",
                    systemImage: "chart.pie",
                    description: Text("还没有人游玩过该难度，暂时无法生成全服统计数据。")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .songStatsRefreshing(presentation == .refreshing)
    }
}

/// Dims stale content and shows a small spinner while the next difficulty loads.
private struct SongStatsRefreshingModifier: ViewModifier {
    let isRefreshing: Bool

    func body(content: Content) -> some View {
        content
            .opacity(isRefreshing ? 0.45 : 1)
            .allowsHitTesting(!isRefreshing)
            .overlay(alignment: .top) {
                if isRefreshing {
                    ProgressView()
                        .padding(.top, 48)
                }
            }
            .animation(.easeInOut(duration: 0.15), value: isRefreshing)
    }
}

extension View {
    func songStatsRefreshing(_ isRefreshing: Bool) -> some View {
        modifier(SongStatsRefreshingModifier(isRefreshing: isRefreshing))
    }
}

/// Shared failure state for stats sub-pages (network errors, as opposed to empty data).
struct SongStatsLoadFailedView: View {
    var onRetry: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("加载失败", systemImage: "wifi.exclamationmark")
        } description: {
            Text("请检查网络后重试")
        } actions: {
            Button("重试", action: onRetry)
                .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Shared Distribution Card

private struct SongRankDistributionCard: View {
    @Environment(\.colorScheme) private var colorScheme

    let summary: SongStatsSummary
    let isMaimai: Bool
    let userBestScore: Double?
    let theme: SongGameTheme

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("全服评级分布")
                    .font(.headline)
                Spacer()
                Text("\(summary.totalPlayed) 人游玩")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            if summary.totalPlayed == 0 || summary.nonZeroRankSlices.isEmpty {
                ContentUnavailableView(
                    "暂无全服统计数据",
                    systemImage: "chart.pie",
                    description: Text("该难度暂无玩家传分统计记录")
                )
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            } else {
                HStack(alignment: .center, spacing: 16) {
                    ZStack {
                        Chart(summary.nonZeroRankSlices) { slice in
                            SectorMark(
                                angle: .value("人数", slice.count),
                                innerRadius: .ratio(0.62),
                                angularInset: 1.5
                            )
                            .cornerRadius(3)
                            .foregroundStyle(rankColor(for: slice.colorIndex))
                        }
                        .chartLegend(.hidden)
                        .frame(width: 144, height: 144)

                        VStack(spacing: 1) {
                            Text("\(summary.totalPlayed)")
                                .font(.title3.weight(.bold).monospacedDigit())
                            Text("总游玩")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }

                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(summary.rankSlices) { slice in
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(rankColor(for: slice.colorIndex))
                                    .frame(width: 8, height: 8)
                                Text(slice.rank)
                                    .font(.caption.weight(.semibold))
                                    .frame(width: 36, alignment: .leading)
                                Spacer(minLength: 4)
                                Text("\(slice.count)")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                Text(String(format: "%.1f%%", slice.ratio * 100))
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.tertiary)
                                    .frame(width: 44, alignment: .trailing)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                }

                Divider()

                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text("平均成绩")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            if let avg = summary.averageScore, let userBestScore {
                                let delta = userBestScore - avg
                                let deltaText = isMaimai
                                    ? String(format: "%@%.2f%%", delta >= 0 ? "+" : "", delta)
                                    : String(format: "%@%.0f", delta >= 0 ? "+" : "", delta)
                                Text(deltaText)
                                    .font(.caption2.weight(.bold).monospacedDigit())
                                    .foregroundStyle(
                                        delta >= 0
                                            ? (colorScheme == .dark
                                                ? SongRGBColor(hex: 0x4CD98A).swiftUIColor
                                                : SongRGBColor(hex: 0x1E9E5A).swiftUIColor)
                                            : Color.secondary
                                    )
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(
                                        Capsule().fill(
                                            delta >= 0
                                                ? SongRGBColor(hex: 0x1E9E5A).swiftUIColor
                                                    .opacity(colorScheme == .dark ? 0.22 : 0.14)
                                                : Color(.tertiarySystemFill)
                                        )
                                    )
                            }
                        }
                        Text(formattedScore(summary.averageScore))
                            .font(.headline.weight(.bold).monospacedDigit())
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .trailing, spacing: 4) {
                        HStack(spacing: 6) {
                            if !summary.highestPlayerDisplay.isEmpty {
                                Text(summary.highestPlayerDisplay.transformingHalfwidthFullwidth())
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                                    .lineLimit(1)
                            }
                            Text("全服最高分")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        Text(summary.highestScore > 0 ? formattedScore(summary.highestScore) : "-")
                            .font(.headline.weight(.bold).monospacedDigit())
                    }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    private func rankColor(for index: Int) -> Color {
        chunithmRankColor[index] ?? theme.primaryColor(for: colorScheme)
    }

    private func formattedScore(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "-" }
        if isMaimai {
            return String(format: "%.4f%%", value)
        }
        return SongDetailLogic.formatChunithmScore(Int(value.rounded()))
    }
}

// MARK: - Maimai Stat View

struct MaimaiSongStatView: View {
    var song: MaimaiSongData
    var stat: CFQMusicStat
    var bestEntry: UserMaimaiBestScoreEntry? = nil
    var diff: Int

    private var summary: SongStatsSummary {
        SongStatsSummary(stat: stat)
    }

    private var chartInfo: (constant: Double, level: String, charter: String, notes: [Int]) {
        SongDifficultyOption.maimaiChartInfo(for: song, levelIndex: diff)
    }

    private var toleranceSummary: MaimaiChartToleranceSummary? {
        guard let chart = song.charts[orNil: diff] else { return nil }
        return MaimaiChartToleranceSummary(chart: chart, isDX: song.type == "DX")
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                SongRankDistributionCard(
                    summary: summary,
                    isMaimai: true,
                    userBestScore: bestEntry?.achievements,
                    theme: .maimai
                )

                toleranceCard
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
        .analyticsScreen(name: "maimai_music_stat_screen")
    }

    @ViewBuilder
    private var toleranceCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("失分与容错参考")
                    .font(.headline)
                Spacer()
                if !chartInfo.charter.isEmpty {
                    Text("谱师 \(chartInfo.charter)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            if let tolerance = toleranceSummary {
                Grid(alignment: .trailing, horizontalSpacing: 10, verticalSpacing: 9) {
                    GridRow {
                        Text("音符")
                            .gridColumnAlignment(.leading)
                        Text("Great")
                        Text("Good")
                        Text("Miss")
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)

                    Divider()

                    ForEach(tolerance.normalRows) { row in
                        GridRow {
                            Text(row.noteType)
                                .font(.subheadline.weight(.semibold))
                                .gridColumnAlignment(.leading)
                            Text(row.greatText)
                            Text(row.goodText)
                            Text(row.missText)
                        }
                        .font(.caption.monospacedDigit())
                    }

                    GridRow {
                        Text("Break")
                            .font(.subheadline.weight(.semibold))
                            .gridColumnAlignment(.leading)
                        Text(tolerance.breakGreatRangeText)
                            .multilineTextAlignment(.trailing)
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                        Text(tolerance.breakGoodText)
                        Text(tolerance.breakMissText)
                    }
                    .font(.caption.monospacedDigit())
                }

                Divider()

                HStack(alignment: .top, spacing: 12) {
                    toleranceKPI(
                        title: "50 / 100 落",
                        value: "\(tolerance.break50LossText) / \(tolerance.break100LossText)"
                    )
                    toleranceKPI(
                        title: "SSS / SSS+ 容错",
                        subtitle: "按 Tap Great 计",
                        value: String(format: "%.1f / %.1f 个", tolerance.lossUntilSSS, tolerance.lossUntilSSSPlus)
                    )
                    toleranceKPI(
                        title: "50落 / Great 比",
                        value: tolerance.breakToGreatRatio.map { String(format: "%.1f", $0) } ?? "-"
                    )
                }
            } else {
                Text("暂无该难度物量数据，无法计算单键失分参考。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 8)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    @ViewBuilder
    private func toleranceKPI(title: String, subtitle: String? = nil, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            if let subtitle {
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Text(value)
                .font(.caption.weight(.bold).monospacedDigit())
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Chunithm Stat View

struct ChunithmSongStatView: View {
    var song: ChunithmMusicData
    var stat: CFQMusicStat
    var scoreEntry: UserChunithmRecentScoreEntry?
    var bestEntry: UserChunithmBestScoreEntry? = nil
    var diff: Int

    private var summary: SongStatsSummary {
        SongStatsSummary(stat: stat)
    }

    private var chartInfo: (constant: Double, level: String, charter: String, enabled: Bool) {
        SongDifficultyOption.chunithmChartInfo(for: song, levelIndex: diff)
    }

    private var toleranceSummary: ChunithmChartToleranceSummary? {
        guard let scoreEntry else { return nil }
        return ChunithmChartToleranceSummary(entry: scoreEntry)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                SongRankDistributionCard(
                    summary: summary,
                    isMaimai: false,
                    userBestScore: bestEntry.map { Double($0.score) },
                    theme: .chunithm
                )

                toleranceCard
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
        .analyticsScreen(name: "chunithm_music_stat_screen")
    }

    @ViewBuilder
    private var toleranceCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("失分与容错参考")
                    .font(.headline)
                Spacer()
                if !chartInfo.charter.isEmpty {
                    Text("谱师 \(chartInfo.charter)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            if let tolerance = toleranceSummary {
                Grid(alignment: .trailing, horizontalSpacing: 14, verticalSpacing: 9) {
                    GridRow {
                        Text("判定")
                            .gridColumnAlignment(.leading)
                        Text("单键扣分")
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)

                    Divider()

                    GridRow {
                        Text("Justice")
                            .font(.subheadline.weight(.semibold))
                            .gridColumnAlignment(.leading)
                        Text("-\(Int(tolerance.justiceLoss.rounded()))")
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                    }

                    GridRow {
                        Text("Attack")
                            .font(.subheadline.weight(.semibold))
                            .gridColumnAlignment(.leading)
                        Text("-\(Int(tolerance.attackLoss.rounded()))")
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                    }

                    GridRow {
                        Text("Miss")
                            .font(.subheadline.weight(.semibold))
                            .gridColumnAlignment(.leading)
                        Text("-\(Int(tolerance.missLoss.rounded()))")
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                    }
                }

                Divider()

                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("总物量")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text("\(tolerance.totalCombo)")
                            .font(.subheadline.weight(.bold).monospacedDigit())
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .leading, spacing: 3) {
                        Text("SSS 容错 (Attack)")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(String(format: "%.1f", tolerance.sssToleranceAttacks))
                            .font(.subheadline.weight(.bold).monospacedDigit())
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .leading, spacing: 3) {
                        Text("SSS+ 容错 (Attack)")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(String(format: "%.1f", tolerance.sssPlusToleranceAttacks))
                            .font(.subheadline.weight(.bold).monospacedDigit())
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                Text("完成一次该难度的游玩并传分后，即可查看基于总物量的单键扣分与 SSS/SSS+ 容错参考。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 6)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }
}
