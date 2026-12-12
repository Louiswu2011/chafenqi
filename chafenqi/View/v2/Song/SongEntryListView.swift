//
//  SongEntryListView.swift
//  chafenqi
//

import SwiftUI

struct SongEntryListView: View {
    @Environment(\.colorScheme) private var colorScheme

    @ObservedObject var user: CFQNUser
    var maiRecords: UserMaimaiRecentScores? = nil
    var chuRecords: UserChunithmRecentScores? = nil
    var theme: SongGameTheme? = nil
    var maiBestScore: Double? = nil
    var chuBestScore: Double? = nil

    private var isMaimai: Bool {
        maiRecords != nil || (chuRecords == nil && user.currentMode == 1)
    }

    private var resolvedTheme: SongGameTheme {
        theme ?? (isMaimai ? .maimai : .chunithm)
    }

    var body: some View {
        Group {
            if !user.isPremium {
                nonPremiumView
                    .analyticsScreen(name: "song_entry_list_not_premium_screen")
            } else if let maiRecords {
                if maiRecords.isEmpty {
                    SongEmptyEntryView()
                } else {
                    maimaiHistoryContent(records: maiRecords)
                        .analyticsScreen(name: "song_entry_list_screen")
                }
            } else if let chuRecords {
                if chuRecords.isEmpty {
                    SongEmptyEntryView()
                } else {
                    chunithmHistoryContent(records: chuRecords)
                        .analyticsScreen(name: "song_entry_list_screen")
                }
            } else {
                SongEmptyEntryView()
            }
        }
    }

    private var nonPremiumView: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 14) {
                    Image(systemName: "lock.circle.fill")
                        .font(.largeTitle)
                        .foregroundStyle(resolvedTheme.primaryColor(for: colorScheme))

                    Text("订阅会员解锁游玩记录")
                        .font(.headline)

                    Text("解锁单曲历史成绩趋势曲线、近期均值对比以及完整游玩回溯。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)

                    NavigationLink {
                        NotPremiumView()
                    } label: {
                        Text("了解会员")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(resolvedTheme.primaryButtonForegroundColor(for: colorScheme))
                            .padding(.horizontal, 22)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(resolvedTheme.primaryColor(for: colorScheme))
                            )
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                }
                .padding(24)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                )
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private func maimaiHistoryContent(records: UserMaimaiRecentScores) -> some View {
        let summary = SongHistorySummary.maimai(records, knownBest: maiBestScore)
        ScrollView {
            VStack(spacing: 16) {
                kpiAndChartCard(
                    playCount: summary.playCount,
                    bestText: summary.bestScore.map { SongDetailLogic.formatMaimaiScore($0) } ?? "-",
                    recent5Text: summary.recent5Average.map { SongDetailLogic.formatMaimaiScore($0) } ?? "-",
                    trendPoints: summary.trendPoints,
                    isMaimai: true
                )

                LazyVStack(spacing: 0) {
                    ForEach(Array(summary.allRecordsDescending.enumerated()), id: \.offset) { index, record in
                        NavigationLink {
                            RecentDetail(user: user, maiEntry: record, hideSongInfo: true)
                        } label: {
                            maimaiHistoryRow(record: record, bestScore: summary.bestScore)
                        }
                        .buttonStyle(.plain)

                        if index < summary.allRecordsDescending.count - 1 {
                            Divider()
                                .padding(.leading, 16)
                        }
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                )
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private func chunithmHistoryContent(records: UserChunithmRecentScores) -> some View {
        let summary = SongHistorySummary.chunithm(records, knownBest: chuBestScore)
        ScrollView {
            VStack(spacing: 16) {
                kpiAndChartCard(
                    playCount: summary.playCount,
                    bestText: summary.bestScore.map { SongDetailLogic.formatChunithmScore(Int($0.rounded())) } ?? "-",
                    recent5Text: summary.recent5Average.map { SongDetailLogic.formatChunithmScore(Int($0.rounded())) } ?? "-",
                    trendPoints: summary.trendPoints,
                    isMaimai: false
                )

                LazyVStack(spacing: 0) {
                    ForEach(Array(summary.allRecordsDescending.enumerated()), id: \.offset) { index, record in
                        NavigationLink {
                            RecentDetail(user: user, chuEntry: record, hideSongInfo: true)
                        } label: {
                            chunithmHistoryRow(record: record, bestScore: summary.bestScore)
                        }
                        .buttonStyle(.plain)

                        if index < summary.allRecordsDescending.count - 1 {
                            Divider()
                                .padding(.leading, 16)
                        }
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                )
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private func kpiAndChartCard(
        playCount: Int,
        bestText: String,
        recent5Text: String,
        trendPoints: [SongScoreTrendPoint],
        isMaimai: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                kpiItem(title: "游玩次数", value: "\(playCount)")
                kpiItem(title: "历史最高", value: bestText)
                kpiItem(title: "近 5 次均值", value: recent5Text)
            }

            Divider()

            SongScoreTrendChartView(
                points: trendPoints,
                theme: resolvedTheme,
                isMaimai: isMaimai,
                interactive: true
            )
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    @ViewBuilder
    private func kpiItem(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.weight(.bold).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func maimaiHistoryRow(record: UserMaimaiRecentScoreEntry, bestScore: Double?) -> some View {
        let judgeBadge = SongDetailLogic.maimaiJudgeBadgeText(from: record.judgeStatus)
        let syncBadge = SongDetailLogic.maimaiSyncBadgeText(from: record.syncStatus)

        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 5) {
                Text(SongDetailLogic.relativeTimeText(from: record.timestamp))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)

                HStack(spacing: 5) {
                    SongGradeBadge(grade: record.rateString)
                    if let judgeBadge {
                        SongStatusBadge(text: judgeBadge, style: .judge)
                    }
                    if let syncBadge {
                        SongStatusBadge(text: syncBadge, style: .sync)
                    }
                }
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 3) {
                Text(SongDetailLogic.formatMaimaiScore(record.achievements))
                    .font(.subheadline.weight(.bold).monospacedDigit())

                if let bestScore {
                    let diff = record.achievements - bestScore
                    if abs(diff) < 0.00005 {
                        Text("最高纪录")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(resolvedTheme.primaryColor(for: colorScheme))
                    } else {
                        Text(String(format: "%.4f%%", diff))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private func chunithmHistoryRow(record: UserChunithmRecentScoreEntry, bestScore: Double?) -> some View {
        let judgeBadge = SongDetailLogic.chunithmJudgeBadgeText(from: record.judgeStatus, compact: true)
        let chainBadge = SongDetailLogic.chunithmChainBadgeText(from: record.chainStatus, compact: true)

        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 5) {
                Text(SongDetailLogic.relativeTimeText(from: record.timestamp))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)

                HStack(spacing: 5) {
                    SongGradeBadge(grade: record.grade)
                    if let judgeBadge {
                        SongStatusBadge(text: judgeBadge, style: .judge)
                    }
                    if let chainBadge {
                        SongStatusBadge(text: chainBadge, style: .sync)
                    }
                }
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 3) {
                Text(SongDetailLogic.formatChunithmScore(record.score))
                    .font(.subheadline.weight(.bold).monospacedDigit())

                if let bestScore {
                    let diff = record.score - Int(bestScore.rounded())
                    if diff == 0 {
                        Text("最高纪录")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(resolvedTheme.primaryColor(for: colorScheme))
                    } else {
                        Text("\(diff)")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}

struct SongEmptyEntryView: View {
    var body: some View {
        ContentUnavailableView(
            "暂无游玩记录",
            systemImage: "music.note.list",
            description: Text("完成一次该难度的游玩并传分后，将在这里记录你的进步曲线。")
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
