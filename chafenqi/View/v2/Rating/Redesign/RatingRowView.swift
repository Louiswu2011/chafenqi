//
//  RatingRowView.swift
//  chafenqi
//
//  One row of a B table / candidate list.
//

import SwiftUI

struct RatingRowView: View {
    let row: RatingRowModel
    let isMaimai: Bool
    let showsTip: Bool
    /// Keeps the tip line in layout (invisible) so the row height settles before the text fades in.
    var reservesTip: Bool = false
    let isFloor: Bool

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var coverSize = 46
    @ScaledMetric(relativeTo: .body) private var rankWidth = 24

    private var theme: SongGameTheme { SongGameTheme(isMaimai: isMaimai) }

    var body: some View {
        HStack(spacing: 10) {
            Text(verbatim: "\(row.rank)")
                .font(.footnote.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(isFloor ? theme.primaryColor(for: colorScheme) : Color.secondary)
                .frame(width: rankWidth)

            SongCoverView(coverURL: row.coverURL, size: coverSize, cornerRadius: 11, withShadow: false)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 5) {
                titleLine
                metaLine
                if let tip = row.tip, showsTip || reservesTip {
                    Label {
                        Text("\(tip.grade) 可 +\(Self.formatGain(tip.gain, isMaimai: isMaimai))")
                    } icon: {
                        Image(systemName: "arrow.up")
                    }
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.green)
                    .opacity(showsTip ? 1 : 0)
                    .accessibilityHidden(!showsTip)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .trailing, spacing: 4) {
                Text(row.scoreText)
                    .font(.system(.callout, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if row.judgeBadge != nil || row.syncBadge != nil {
                    HStack(spacing: 3) {
                        if let judge = row.judgeBadge {
                            RatingMiniBadge(text: judge, tint: .orange)
                        }
                        if let sync = row.syncBadge {
                            RatingMiniBadge(text: sync, tint: .teal)
                        }
                    }
                }
            }
        }
        .padding(.vertical, 10)
        .padding(.leading, 10)
        .padding(.trailing, 14)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private var titleLine: some View {
        HStack(spacing: 5) {
            if row.isDX {
                Text("DX")
                    .font(.system(size: 9.5, weight: .heavy))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1.5)
                    .foregroundStyle(theme.primaryColor(for: colorScheme))
                    .background(theme.softTintColor(for: colorScheme), in: .capsule)
            }
            Text(row.title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
        }
    }

    private var metaLine: some View {
        HStack(spacing: 6) {
            Text("\(SongListLogic.difficultyShortName(for: row.levelIndex, isMaimai: isMaimai)) \(row.constant, specifier: "%.1f")")
                .font(.caption2.weight(.bold))
                .monospacedDigit()
                .padding(.horizontal, 6.5)
                .padding(.vertical, 2)
                .foregroundStyle(theme.difficultySolidForegroundColor(for: row.levelIndex))
                .background(theme.difficultyColor(for: row.levelIndex), in: .capsule)
                .fixedSize()
                .layoutPriority(1)
            HStack(spacing: 3) {
                Text("Rating")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(row.ratingText)
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
            }
        }
        .lineLimit(1)
    }

    static func formatGain(_ gain: Double, isMaimai: Bool) -> String {
        isMaimai ? String(Int(gain)) : String(format: "%.2f", gain)
    }
}

struct RatingMiniBadge: View {
    let text: String
    let tint: Color

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .bold))
            .monospacedDigit()
            .lineLimit(1)
            .padding(.horizontal, 5.5)
            .padding(.vertical, 2)
            .foregroundStyle(tint)
            .background(tint.opacity(0.16), in: .capsule)
    }
}

#Preview("Rating rows") {
    let rows = [
        RatingRowModel(
            id: "1", rank: 1, title: "Sample Song A", isDX: true, levelIndex: 3, constant: 14.8,
            ratingValue: 320, ratingText: "320", scoreText: "100.1158%", gridScoreText: "100.1158",
            judgeBadge: "FC+", syncBadge: "FS+", tip: RatingGainTip(grade: "SSS+", gain: 13),
            coverURL: nil, maiSong: nil, chuSong: nil
        ),
        RatingRowModel(
            id: "2", rank: 35, title: "Sample Song B", isDX: false, levelIndex: 2, constant: 13.9,
            ratingValue: 293, ratingText: "293", scoreText: "99.6258%", gridScoreText: "99.6258",
            judgeBadge: nil, syncBadge: nil, tip: nil, coverURL: nil, maiSong: nil, chuSong: nil
        ),
    ]
    VStack(spacing: 0) {
        ForEach(rows) { row in
            RatingRowView(row: row, isMaimai: true, showsTip: true, isFloor: row.rank == 35)
        }
    }
    .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20, style: .continuous))
    .padding()
    .background(Color(.systemGroupedBackground))
}
