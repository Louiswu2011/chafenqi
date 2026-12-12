//
//  GlobalLeaderboardRowView.swift
//  chafenqi
//
//  One row of the national leaderboard card.
//

import SwiftUI

struct GlobalLeaderboardRowView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let row: GlobalLeaderboardRow
    let unit: String
    let theme: SongGameTheme
    var isSelf: Bool = false
    var isPulsing: Bool = false
    var highlight: Range<String.Index>? = nil
    var showsSeparator: Bool = true

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        GlobalLeaderboardRankBadge(rank: row.rank, isSelf: isSelf, theme: theme, minWidth: 0)
                        nameLabel
                    }
                    valueLabel
                }
            } else {
                HStack(spacing: 8) {
                    GlobalLeaderboardRankBadge(rank: row.rank, isSelf: isSelf, theme: theme)
                    nameLabel
                    Spacer(minLength: 8)
                    valueLabel
                }
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, 16)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
        .background {
            rowTint.animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: isPulsing)
        }
        .overlay(alignment: .top) {
            if showsSeparator {
                Color(.separator)
                    .frame(height: 0.5)
                    .padding(.leading, 68)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var rowTint: Color {
        guard isSelf else { return .clear }
        let soft = theme.softTintColor(for: colorScheme)
        return isPulsing ? theme.primaryColor(for: colorScheme).opacity(0.3) : soft
    }

    private var nameLabel: some View {
        HStack(spacing: 6) {
            Text(highlightedName)
                .font(.subheadline.weight(isSelf ? .bold : .medium))
                .lineLimit(1)
                .truncationMode(.tail)
            if isSelf {
                Text("我")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Color(.systemBackground))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1.5)
                    .background(Capsule().fill(theme.primaryColor(for: colorScheme)))
                    .fixedSize()
            }
        }
    }

    private var valueLabel: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(row.valueText)
                .font(.subheadline.weight(.semibold).monospacedDigit())
            if !unit.isEmpty {
                Text(unit)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .lineLimit(1)
        .fixedSize(horizontal: true, vertical: false)
    }

    private var highlightedName: AttributedString {
        var text = AttributedString(row.displayName)
        if let highlight, let range = Range(highlight, in: text) {
            text[range].backgroundColor = theme.primaryColor(for: colorScheme).opacity(0.25)
        }
        return text
    }

    private var accessibilityText: String {
        let suffix = isSelf ? "（我）" : ""
        return "第 \(row.rank) 名，\(row.displayName)\(suffix)，\(row.valueText)\(unit)"
    }
}

#Preview {
    VStack(spacing: 0) {
        GlobalLeaderboardRowView(
            row: GlobalLeaderboardRow(uid: 1, displayName: "Alice", value: 16642, valueText: "16,642", rank: 1),
            unit: "", theme: .maimai, showsSeparator: false
        )
        GlobalLeaderboardRowView(
            row: GlobalLeaderboardRow(uid: 2, displayName: "我自己", value: 16000, valueText: "16,000", rank: 37),
            unit: "", theme: .maimai, isSelf: true
        )
    }
    .background(Color(.secondarySystemGroupedBackground))
}
