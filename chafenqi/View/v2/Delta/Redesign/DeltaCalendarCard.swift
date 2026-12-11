//
//  DeltaCalendarCard.swift
//  chafenqi
//

import SwiftUI

/// Collapsible monthly attendance calendar (`D1`) with Monday-first grid and per-day NavigationLinks to `D4`.
struct DeltaCalendarCard: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ObservedObject var user: CFQNUser
    let allSessions: [DeltaSessionItem]
    let isMaimai: Bool
    let theme: SongGameTheme

    @State private var isExpanded = false
    @State private var displayedMonth: DeltaYearMonth

    init(
        user: CFQNUser,
        allSessions: [DeltaSessionItem],
        isMaimai: Bool,
        theme: SongGameTheme
    ) {
        self.user = user
        self.allSessions = allSessions
        self.isMaimai = isMaimai
        self.theme = theme
        _displayedMonth = State(initialValue: DeltaCalendarLogic.defaultYearMonth(for: allSessions))
    }

    private var accentColor: Color {
        theme.primaryColor(for: colorScheme)
    }

    private var bounds: ClosedRange<DeltaYearMonth>? {
        DeltaCalendarLogic.monthBounds(for: allSessions)
    }

    private var monthModel: DeltaCalendarMonth {
        DeltaCalendarLogic.makeMonth(
            for: displayedMonth,
            sessions: allSessions,
            isMaimai: isMaimai
        )
    }

    var body: some View {
        let currentMonth = monthModel

        VStack(spacing: 0) {
            headerButton(month: currentMonth)

            if isExpanded {
                Color(.separator)
                    .frame(height: 0.5)

                VStack(spacing: 12) {
                    monthSwitcherBar(month: currentMonth)

                    weekdayHeaderRow

                    calendarGrid(cells: currentMonth.cells)

                    Color(.separator)
                        .frame(height: 0.5)

                    footerRow(summaryText: currentMonth.footerSummaryText)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .transition(reduceMotion ? .identity : .opacity)
            }
        }
        .background(
            Color(.secondarySystemGroupedBackground),
            in: .rect(cornerRadius: 20, style: .continuous)
        )
        .clipShape(.rect(cornerRadius: 20, style: .continuous))
        .sensoryFeedback(.selection, trigger: isExpanded)
        .sensoryFeedback(.selection, trigger: displayedMonth)
        .onChange(of: isMaimai) { _, _ in
            displayedMonth = DeltaCalendarLogic.defaultYearMonth(for: allSessions)
        }
        .onChange(of: allSessions.count) { _, _ in
            if let bounds {
                if !bounds.contains(displayedMonth) {
                    displayedMonth = DeltaCalendarLogic.defaultYearMonth(for: allSessions)
                }
            } else {
                displayedMonth = DeltaCalendarLogic.defaultYearMonth(for: allSessions)
            }
        }
    }

    private func headerButton(month: DeltaCalendarMonth) -> some View {
        Button {
            if reduceMotion {
                isExpanded.toggle()
            } else {
                withAnimation(.snappy(duration: 0.25)) {
                    isExpanded.toggle()
                }
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "calendar")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(accentColor)
                    .frame(width: 28, height: 28)
                    .background(
                        theme.softTintColor(for: colorScheme),
                        in: .rect(cornerRadius: 8, style: .continuous)
                    )

                Text("出勤日历")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)

                if !isExpanded {
                    DeltaTrendPill(
                        text: month.collapsedBadgeText,
                        trend: month.netDeltaTrend,
                        compact: true
                    )
                }

                Spacer(minLength: 8)

                HStack(spacing: 4) {
                    Text(isExpanded ? "收起" : "展开")
                        .font(.caption.weight(.medium))
                    Image(systemName: "chevron.down")
                        .font(.caption2.weight(.semibold))
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }
                .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private func monthSwitcherBar(month: DeltaCalendarMonth) -> some View {
        HStack(spacing: 8) {
            Button {
                displayedMonth = DeltaCalendarLogic.steppedMonth(
                    from: displayedMonth,
                    by: -1,
                    within: bounds
                )
            } label: {
                Image(systemName: "chevron.left")
                    .font(.subheadline.weight(.semibold))
                    .frame(width: 36, height: 30)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(!month.canGoPrevious)
            .foregroundStyle(month.canGoPrevious ? Color.primary : Color.secondary.opacity(0.35))
            .accessibilityLabel("上个月")

            Spacer(minLength: 4)

            HStack(spacing: 6) {
                Text(month.titleText)
                    .font(.subheadline.weight(.bold).monospacedDigit())
                    .foregroundStyle(.primary)

                if month.attendanceCount > 0 {
                    DeltaTrendPill(
                        text: month.expandedBadgeText,
                        trend: month.netDeltaTrend,
                        compact: true
                    )
                }
            }

            Spacer(minLength: 4)

            Button {
                displayedMonth = DeltaCalendarLogic.steppedMonth(
                    from: displayedMonth,
                    by: 1,
                    within: bounds
                )
            } label: {
                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.semibold))
                    .frame(width: 36, height: 30)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(!month.canGoNext)
            .foregroundStyle(month.canGoNext ? Color.primary : Color.secondary.opacity(0.35))
            .accessibilityLabel("下个月")
        }
    }

    private var weekdayHeaderRow: some View {
        Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            GridRow {
                ForEach(DeltaCalendarLogic.weekdayHeaders, id: \.self) { label in
                    Text(label)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func calendarGrid(cells: [DeltaCalendarCell]) -> some View {
        let rows = stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<min($0 + 7, cells.count)]) }
        return Grid(horizontalSpacing: 4, verticalSpacing: 6) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                GridRow {
                    ForEach(row) { cell in
                        calendarCell(cell)
                    }
                }
            }
        }
        .transaction { $0.animation = nil }
    }

    @ViewBuilder
    private func calendarCell(_ cell: DeltaCalendarCell) -> some View {
        if cell.isEmptySlot {
            Color.clear
                .frame(maxWidth: .infinity, minHeight: 44, maxHeight: 44)
        } else if let session = cell.session, let day = cell.day {
            let targetIndex = allSessions.firstIndex(where: { $0.id == session.id }) ?? session.index
            NavigationLink {
                DeltaDetailView(
                    user: user,
                    sessions: allSessions,
                    initialIndex: targetIndex
                )
            } label: {
                attendanceCell(day: day, deltaText: cell.deltaText, trend: cell.trend)
            }
            .buttonStyle(.plain)
        } else if let day = cell.day {
            Text("\(day)")
                .font(.footnote.monospacedDigit())
                .foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity, minHeight: 44, maxHeight: 44)
        }
    }

    private func attendanceCell(day: Int, deltaText: String?, trend: HomeDeltaTrend?) -> some View {
        let resolvedTrend = trend ?? .flat
        return VStack(spacing: 1) {
            Text("\(day)")
                .font(.footnote.weight(.bold).monospacedDigit())
                .foregroundStyle(.primary)

            Text(deltaText ?? "•")
                .font(.system(size: 9.5, weight: .bold).monospacedDigit())
                .foregroundStyle(DeltaSemanticPalette.foregroundColor(for: resolvedTrend, colorScheme: colorScheme))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, minHeight: 44, maxHeight: 44)
        .padding(.horizontal, 2)
        .background(
            DeltaSemanticPalette.backgroundColor(for: resolvedTrend, colorScheme: colorScheme),
            in: .rect(cornerRadius: 10, style: .continuous)
        )
    }

    private func footerRow(summaryText: String) -> some View {
        HStack {
            Text(summaryText)
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)

            Spacer(minLength: 8)

            Text("轻点出勤日查看详情")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
    }
}
