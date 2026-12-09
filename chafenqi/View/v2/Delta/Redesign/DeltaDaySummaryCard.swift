//
//  DeltaDaySummaryCard.swift
//  chafenqi
//

import SwiftUI

/// D4 hero summary card with Rating/PC snapshots and 3-column game-specific footer.
struct DeltaDaySummaryCard: View {
    @Environment(\.colorScheme) private var colorScheme

    let session: DeltaSessionItem

    private var heroBadgeText: String {
        session.hasSnapshot ? "Rating \(session.ratingDeltaText)" : "无快照"
    }

    private var subtitleText: Text {
        let base = Text("\(session.timeRangeText) · 时长 \(session.durationText)")
        if !session.isMaimai, let goldText = session.goldDeltaText {
            let nonBreakingGold = goldText.replacingOccurrences(of: " ", with: "\u{00A0}")
            return Text("\(base) · \(Text(nonBreakingGold))")
        }
        return base
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(session.fullDateText) \(session.weekdayText)")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.primary)

                    subtitleText
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 8)

                DeltaTrendPill(text: heroBadgeText, trend: session.ratingTrend)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)

            Color(.separator)
                .frame(height: 0.5)

            HStack(spacing: 0) {
                snapshotCell(
                    title: "当日结算 Rating",
                    value: session.ratingText,
                    deltaText: (session.hasSnapshot && session.hasDelta) ? session.ratingDeltaText : nil,
                    deltaTrend: session.ratingTrend
                )

                Color(.separator)
                    .frame(width: 0.5)
                    .padding(.vertical, 12)

                snapshotCell(
                    title: "总游玩次数 (PC)",
                    value: session.totalPlayCountText,
                    deltaText: session.playCountDeltaText,
                    deltaTrend: session.playCountDeltaTrend
                )
            }
            .fixedSize(horizontal: false, vertical: true)

            Color(.separator)
                .frame(height: 0.5)

            HStack(spacing: 0) {
                if session.isMaimai {
                    footerCell(title: "平均达成率", value: session.averageScoreText, valueColor: .primary)
                    Color(.separator).frame(width: 0.5).padding(.vertical, 10)
                    footerCell(title: "新纪录", value: "\(session.newRecordCount) 曲", valueColor: .primary)
                    Color(.separator).frame(width: 0.5).padding(.vertical, 10)
                    footerCell(title: "估算花费", value: session.estimatedCostText, valueColor: .primary)
                } else {
                    footerCell(title: "平均分数", value: session.averageScoreText, valueColor: .primary)
                    Color(.separator).frame(width: 0.5).padding(.vertical, 10)
                    footerCell(
                        title: "OP 变化",
                        value: session.overpowerDeltaText,
                        valueColor: session.overpowerTrend == .flat
                            ? .primary
                            : DeltaSemanticPalette.foregroundColor(for: session.overpowerTrend, colorScheme: colorScheme)
                    )
                    Color(.separator).frame(width: 0.5).padding(.vertical, 10)
                    footerCell(title: "估算花费", value: session.estimatedCostText, valueColor: .primary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .background(Color(.tertiarySystemFill).opacity(0.30))
        }
        .background(
            Color(.secondarySystemGroupedBackground),
            in: .rect(cornerRadius: 20, style: .continuous)
        )
        .clipShape(.rect(cornerRadius: 20, style: .continuous))
    }

    private func snapshotCell(
        title: String,
        value: String,
        deltaText: String?,
        deltaTrend: HomeDeltaTrend
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(value)
                    .font(.system(size: 24, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.primary)
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                if let deltaText {
                    Text(deltaText)
                        .font(.footnote.weight(.bold).monospacedDigit())
                        .foregroundStyle(DeltaSemanticPalette.foregroundColor(for: deltaTrend, colorScheme: colorScheme))
                        .contentTransition(.numericText())
                        .lineLimit(1)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
    }

    private func footerCell(title: String, value: String, valueColor: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Text(value)
                .font(.subheadline.weight(.bold).monospacedDigit())
                .foregroundStyle(valueColor)
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }
}

#Preview {
    let cal = Calendar.current
    let now = Int(Date().timeIntervalSince1970)
    let maiRecords = CFQMaimaiDayRecords(
        recents: [
            UserMaimaiRecentScoreEntry(
                timestamp: now - 3000, musicId: 101, difficulty: "Master", type: "DX",
                achievements: 100.8421, newRecord: true, dxScore: 0, judgeStatus: "ap", syncStatus: "fdx",
                noteTap: [], noteHold: [], noteSlide: [], noteTouch: [], noteBreak: [],
                maxCombo: "", maxSync: "", players: []
            ),
            UserMaimaiRecentScoreEntry(
                timestamp: now, musicId: 102, difficulty: "Master", type: "DX",
                achievements: 100.1200, newRecord: false, dxScore: 0, judgeStatus: "fc", syncStatus: "",
                noteTap: [], noteHold: [], noteSlide: [], noteTouch: [], noteBreak: [],
                maxCombo: "", maxSync: "", players: []
            ),
        ],
        deltas: [
            UserMaimaiPlayerInfoEntry(
                timestamp: now, nickname: "Lumina", trophy: "", rating: 15840, maxRating: 15840,
                stars: 0, charUrl: "", gradeUrl: "", playCount: 1284, stats: ""
            )
        ],
        calendar: cal
    )
    let items = DeltaRedesignLogic.maimaiSessions(from: maiRecords, calendar: cal)
    return Group {
        if let first = items.first {
            DeltaDaySummaryCard(session: first)
                .padding()
                .background(Color(.systemGroupedBackground))
        }
    }
}
