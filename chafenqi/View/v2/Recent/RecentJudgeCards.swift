//
//  RecentJudgeCards.swift
//  chafenqi
//
//  Created for chafenqi iOS 17 recent play redesign.
//

import SwiftUI

// MARK: - Judge Semantic Colors

enum RecentJudgeColors {
    static func color(for column: MaimaiJudgeColumn, colorScheme: ColorScheme) -> Color {
        switch column {
        case .critical:
            return SongRGBColor(hex: colorScheme == .dark ? 0xFFD147 : 0xD98A00).swiftUIColor
        case .perfect:
            return SongRGBColor(hex: colorScheme == .dark ? 0xFF9F38 : 0xC86A00).swiftUIColor
        case .great:
            return SongRGBColor(hex: colorScheme == .dark ? 0xFF6B9D : 0xD6336C).swiftUIColor
        case .good:
            return SongRGBColor(hex: colorScheme == .dark ? 0x4CD98A : 0x1E9E5A).swiftUIColor
        case .miss:
            return .secondary
        }
    }

    static func color(for kind: ChunithmJudgeKind, colorScheme: ColorScheme) -> Color {
        switch kind {
        case .critical: return color(for: MaimaiJudgeColumn.critical, colorScheme: colorScheme)
        case .justice: return color(for: MaimaiJudgeColumn.perfect, colorScheme: colorScheme)
        case .attack: return color(for: MaimaiJudgeColumn.great, colorScheme: colorScheme)
        case .miss: return .secondary
        }
    }

    static func starColor(for colorScheme: ColorScheme) -> Color {
        SongRGBColor(hex: colorScheme == .dark ? 0xFFD147 : 0xF5A623).swiftUIColor
    }
}

// MARK: - Flow Layout & Shared Badges

struct RecentFlowLayout: Layout {
    var spacing: CGFloat = 6
    var lineSpacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else { return .zero }

        let maxWidth = proposal.width ?? .infinity
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var currentRowHeight: CGFloat = 0
        var maxRowWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > 0 && currentX + size.width > maxWidth {
                maxRowWidth = max(maxRowWidth, currentX - spacing)
                currentX = 0
                currentY += currentRowHeight + lineSpacing
                currentRowHeight = 0
            }
            currentX += size.width + spacing
            currentRowHeight = max(currentRowHeight, size.height)
        }

        maxRowWidth = max(maxRowWidth, max(0, currentX - spacing))
        let totalHeight = currentY + currentRowHeight
        let resolvedWidth = maxWidth.isFinite ? maxWidth : maxRowWidth
        return CGSize(width: resolvedWidth, height: totalHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX = bounds.minX
        var currentY = bounds.minY
        var currentRowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > bounds.minX && currentX + size.width > bounds.maxX {
                currentX = bounds.minX
                currentY += currentRowHeight + lineSpacing
                currentRowHeight = 0
            }
            subview.place(
                at: CGPoint(x: currentX, y: currentY),
                anchor: .topLeading,
                proposal: ProposedViewSize(size)
            )
            currentX += size.width + spacing
            currentRowHeight = max(currentRowHeight, size.height)
        }
    }
}

struct RecentSolidMetaCapsule: View {
    @Environment(\.colorScheme) private var colorScheme

    let text: String
    var isAccent: Bool = false
    var theme: SongGameTheme = .maimai
    var neutralForeground: Color = .primary

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(isAccent ? theme.primaryColor(for: colorScheme) : neutralForeground)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background {
                if isAccent {
                    Capsule().fill(theme.softTintColor(for: colorScheme))
                } else {
                    Capsule().fill(Color(.tertiarySystemFill))
                }
            }
            .lineLimit(1)
    }
}

struct RecentNewRecordBadge: View {
    @Environment(\.colorScheme) private var colorScheme

    var compact: Bool = false

    private var foreground: Color {
        SongRGBColor(hex: colorScheme == .dark ? 0xFFD147 : 0xB87400).swiftUIColor
    }

    private var background: Color {
        SongRGBColor(hex: 0xEBA800).swiftUIColor
            .opacity(colorScheme == .dark ? 0.24 : 0.16)
    }

    private var border: Color {
        SongRGBColor(hex: colorScheme == .dark ? 0xFFD147 : 0xEBA800).swiftUIColor
            .opacity(0.65)
    }

    var body: some View {
        HStack(spacing: compact ? 2 : 4) {
            Image(systemName: "sparkles")
                .font(compact ? .system(size: 8.5, weight: .bold) : .caption2.weight(.bold))
            Text(compact ? "NEW" : "NEW RECORD")
                .font(compact ? .system(size: 10, weight: .bold) : .caption.weight(.bold))
        }
        .foregroundStyle(foreground)
        .padding(.horizontal, compact ? 6 : 9)
        .padding(.vertical, compact ? 2 : 4)
        .background(Capsule().fill(background))
        .overlay(Capsule().strokeBorder(border, lineWidth: 0.75))
        .lineLimit(1)
        .accessibilityLabel(Text("新纪录"))
    }
}

// MARK: - Maimai Judge Card

struct MaimaiRecentJudgeCard: View {
    @Environment(\.colorScheme) private var colorScheme

    let summary: MaimaiRecentJudgeSummary
    var showLossToggle: Bool = true
    @Binding var showLoss: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Text("判定详情")
                    .font(.title3.bold())
                Spacer()
                if showLossToggle && summary.hasAnyLossData {
                    HStack(spacing: 6) {
                        Text("显示扣分")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        Toggle("显示扣分", isOn: $showLoss)
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.mini)
                            .tint(SongGameTheme.maimai.primaryColor(for: colorScheme))
                    }
                    .sensoryFeedback(.selection, trigger: showLoss)
                }
            }

            Grid(alignment: .trailing, horizontalSpacing: 6, verticalSpacing: 10) {
                GridRow {
                    Text("")
                        .gridColumnAlignment(.leading)
                    ForEach(MaimaiJudgeColumn.allCases, id: \.rawValue) { column in
                        Text(column.headerTitle)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(RecentJudgeColors.color(for: column, colorScheme: colorScheme))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                }

                ForEach(summary.rows) { row in
                    GridRow {
                        Text(row.kind.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .gridColumnAlignment(.leading)
                            .fixedSize(horizontal: true, vertical: false)

                        ForEach(row.cells) { cell in
                            VStack(alignment: .trailing, spacing: 1) {
                                Text(cell.displayCount)
                                    .font(.subheadline.weight(cell.isZeroOrEmpty ? .regular : .semibold).monospacedDigit())
                                    .foregroundStyle(cellTextColor(for: cell))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)

                                if showLoss, let lossText = cell.lossText {
                                    Text(lossText)
                                        .font(.system(size: 10, weight: .medium).monospacedDigit())
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.72)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .trailing)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }

            Divider()

            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("MAX COMBO")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 4) {
                        Text(summary.maxCombo.displayText)
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)

                        if summary.maxCombo.isFullCombo {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(RecentJudgeColors.color(for: .good, colorScheme: colorScheme))
                                .accessibilityLabel(Text("Full Combo"))
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 4) {
                        Text("DX 分数")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 4)
                        if let dx = summary.dxScoreSummary {
                            dxStarsView(stars: dx.stars)
                        }
                    }

                    if let dx = summary.dxScoreSummary {
                        Text("\(SongDetailLogic.formatChunithmScore(dx.score)) / \(SongDetailLogic.formatChunithmScore(dx.maxScore))")
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)

                        dxProgressBar(ratio: dx.ratio)
                    } else if summary.rawDXScore > 0 {
                        Text(SongDetailLogic.formatChunithmScore(summary.rawDXScore))
                            .font(.subheadline.weight(.bold).monospacedDigit())
                    } else {
                        Text("-")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    private func cellTextColor(for cell: MaimaiJudgeCell) -> Color {
        if cell.isZeroOrEmpty {
            return Color(.tertiaryLabel)
        }
        switch cell.column {
        case .critical, .perfect:
            return .primary
        case .great:
            return RecentJudgeColors.color(for: .great, colorScheme: colorScheme)
        case .good:
            return RecentJudgeColors.color(for: .good, colorScheme: colorScheme)
        case .miss:
            return .primary
        }
    }

    private func dxStarsView(stars: Int) -> some View {
        let starColor = RecentJudgeColors.starColor(for: colorScheme)
        return HStack(spacing: 1.5) {
            ForEach(0..<5, id: \.self) { index in
                Image(systemName: index < stars ? "star.fill" : "star")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(index < stars ? starColor : Color(.tertiaryLabel))
            }
        }
        .fixedSize()
        .accessibilityLabel(Text("\(stars) 星"))
    }

    private func dxProgressBar(ratio: Double) -> some View {
        let clamped = min(max(ratio, 0), 1)
        return GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color(.tertiarySystemFill))
                Capsule()
                    .fill(SongGameTheme.maimai.primaryColor(for: colorScheme))
                    .frame(width: proxy.size.width * clamped)
            }
        }
        .frame(height: 4)
    }
}

// MARK: - Maimai Sync & Companion Card

struct MaimaiSyncCompanionCard: View {
    let summary: MaimaiSyncCompanionSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("同步与同行")
                    .font(.headline)
                Spacer(minLength: 8)
                if let maxSyncText = summary.maxSyncText {
                    HStack(spacing: 5) {
                        Text("MAX SYNC")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(maxSyncText)
                            .font(.subheadline.weight(.bold).monospacedDigit())
                    }
                }
            }

            if !summary.players.isEmpty {
                HStack(alignment: .center, spacing: 8) {
                    Text("同行玩家")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: true, vertical: false)

                    RecentFlowLayout(spacing: 6, lineSpacing: 6) {
                        ForEach(Array(summary.players.enumerated()), id: \.offset) { _, player in
                            RecentSolidMetaCapsule(text: player)
                        }
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }
}

// MARK: - Chunithm Judge Card

struct ChunithmRecentJudgeCard: View {
    @Environment(\.colorScheme) private var colorScheme

    let summary: ChunithmRecentJudgeSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Text("判定详情")
                    .font(.title3.bold())
                Spacer()
                Text("总物量 \(SongDetailLogic.formatChunithmScore(summary.totalNotes))")
                    .font(.caption.weight(.medium).monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            stackedRatioBar

            VStack(spacing: 9) {
                ForEach(summary.segments) { segment in
                    let isZero = segment.count == 0
                    let dotColor = RecentJudgeColors.color(for: segment.kind, colorScheme: colorScheme)

                    HStack(spacing: 8) {
                        Circle()
                            .fill(isZero ? dotColor.opacity(0.35) : dotColor)
                            .frame(width: 8, height: 8)

                        Text(segment.kind.title)
                            .font(.subheadline.weight(isZero ? .regular : .semibold))
                            .foregroundStyle(isZero ? Color(.tertiaryLabel) : .primary)

                        Spacer(minLength: 8)

                        HStack(spacing: 5) {
                            Text(SongDetailLogic.formatChunithmScore(segment.count))
                                .font(.subheadline.weight(isZero ? .regular : .semibold).monospacedDigit())
                                .foregroundStyle(isZero ? Color(.tertiaryLabel) : .primary)

                            if let lossText = segment.lossText {
                                Text("(\(lossText))")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }

            Divider()

            HStack(spacing: 6) {
                ForEach(summary.noteAccuracies) { item in
                    VStack(spacing: 3) {
                        Text(item.label)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Text(item.valueText)
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundStyle(item.valueText == "-" ? Color(.tertiaryLabel) : .primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .padding(.vertical, 8)
                    .padding(.horizontal, 4)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color(.tertiarySystemFill))
                    )
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    private var stackedRatioBar: some View {
        let activeSegments = summary.segments.filter { $0.count > 0 }

        return GeometryReader { proxy in
            if activeSegments.isEmpty || summary.totalNotes <= 0 {
                Capsule()
                    .fill(Color(.tertiarySystemFill))
            } else {
                let gap: CGFloat = activeSegments.count > 1 ? 1.5 : 0
                let availableWidth = max(0, proxy.size.width - gap * CGFloat(activeSegments.count - 1))
                let widths = segmentWidths(for: activeSegments, totalWidth: availableWidth)

                HStack(spacing: gap) {
                    ForEach(Array(activeSegments.enumerated()), id: \.element.id) { index, segment in
                        Rectangle()
                            .fill(RecentJudgeColors.color(for: segment.kind, colorScheme: colorScheme))
                            .frame(width: widths[index])
                    }
                }
                .clipShape(Capsule())
            }
        }
        .frame(height: 10)
    }

    private func segmentWidths(for activeSegments: [ChunithmJudgeSegment], totalWidth: CGFloat) -> [CGFloat] {
        guard totalWidth > 0, !activeSegments.isEmpty else {
            return Array(repeating: 0, count: activeSegments.count)
        }
        let minSegmentWidth: CGFloat = min(3.0, totalWidth / CGFloat(activeSegments.count))
        let rawWidths = activeSegments.map { max(minSegmentWidth, totalWidth * CGFloat($0.ratio)) }
        let rawSum = rawWidths.reduce(0, +)
        guard rawSum > 0 else {
            return Array(repeating: 0, count: activeSegments.count)
        }
        let scale = totalWidth / rawSum
        return rawWidths.map { $0 * scale }
    }
}
