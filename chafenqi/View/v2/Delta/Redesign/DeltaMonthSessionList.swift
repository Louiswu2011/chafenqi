//
//  DeltaMonthSessionList.swift
//  chafenqi
//

import SwiftUI

/// Monthly grouped attendance list (`D1`) with `仅看涨分` toggle and per-session NavigationLinks to `D4`.
struct DeltaMonthSessionList: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ObservedObject var user: CFQNUser
    let allSessions: [DeltaSessionItem]
    let theme: SongGameTheme

    @State private var onlyGain = false

    private var accentColor: Color {
        theme.primaryColor(for: colorScheme)
    }

    private var groups: [DeltaMonthGroup] {
        DeltaMonthGroup.build(from: allSessions, onlyGain: onlyGain)
    }

    var body: some View {
        let currentGroups = groups

        VStack(alignment: .leading, spacing: 12) {
            sectionHeader

            if currentGroups.isEmpty {
                emptyGainCard
            } else {
                LazyVStack(alignment: .leading, spacing: 14) {
                    ForEach(currentGroups) { group in
                        monthSection(group)
                    }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: onlyGain)
    }

    private var sectionHeader: some View {
        HStack(alignment: .center, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("出勤明细")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.primary)

                Text("共 \(allSessions.count) 次")
                    .font(.caption.weight(.medium).monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            Button {
                if reduceMotion {
                    onlyGain.toggle()
                } else {
                    withAnimation(.snappy(duration: 0.22)) {
                        onlyGain.toggle()
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    if onlyGain {
                        Image(systemName: "checkmark")
                            .font(.caption2.weight(.bold))
                    }
                    Text("仅看涨分")
                        .font(.caption.weight(.semibold))
                }
                .foregroundStyle(onlyGain ? theme.primaryButtonForegroundColor(for: colorScheme) : .secondary)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(
                    onlyGain ? accentColor : Color(.secondarySystemGroupedBackground),
                    in: Capsule()
                )
            }
            .buttonStyle(.plain)
        }
    }

    private func monthSection(_ group: DeltaMonthGroup) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(group.titleText)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.secondary)

                Spacer(minLength: 8)

                Text(group.countText)
                    .font(.caption.weight(.medium).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 4)

            VStack(spacing: 0) {
                ForEach(Array(group.items.enumerated()), id: \.element.id) { index, item in
                    let targetIndex = allSessions.firstIndex(where: { $0.id == item.id }) ?? item.index
                    NavigationLink {
                        DeltaDetailView(
                            user: user,
                            sessions: allSessions,
                            initialIndex: targetIndex
                        )
                    } label: {
                        sessionRow(item)
                    }
                    .buttonStyle(.plain)

                    if index < group.items.count - 1 {
                        Color(.separator)
                            .frame(height: 0.5)
                            .padding(.leading, 70)
                    }
                }
            }
            .background(
                Color(.secondarySystemGroupedBackground),
                in: .rect(cornerRadius: 20, style: .continuous)
            )
            .clipShape(.rect(cornerRadius: 20, style: .continuous))
        }
    }

    private func sessionRow(_ item: DeltaSessionItem) -> some View {
        HStack(spacing: 12) {
            VStack(spacing: 0) {
                Text(item.rowBadgeCountText)
                    .font(.system(size: 16, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(accentColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                Text("首")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(accentColor)
            }
            .frame(width: 44, height: 44)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(item.playCountText)
            .background(
                theme.softTintColor(for: colorScheme),
                in: .rect(cornerRadius: 11, style: .continuous)
            )

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(item.rowTitleText)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    if item.newRecordCount > 0 {
                        Text("NEW ×\(item.newRecordCount)")
                            .font(.system(size: 10, weight: .bold).monospacedDigit())
                            .foregroundStyle(accentColor)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(theme.softTintColor(for: colorScheme), in: Capsule())
                    }
                }

                Text(item.rowSubtitleText)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Spacer(minLength: 6)

            VStack(alignment: .trailing, spacing: 4) {
                Text(item.ratingText)
                    .font(.subheadline.weight(.bold).monospacedDigit())
                    .foregroundStyle(.primary)

                if item.hasSnapshot {
                    DeltaTrendPill(
                        text: item.ratingDeltaText,
                        trend: item.ratingTrend,
                        compact: true
                    )
                }
            }

            Image(systemName: "chevron.right")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .contentShape(.rect)
    }

    private var emptyGainCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "chart.line.uptrend.xyaxis")
                .font(.title2)
                .foregroundStyle(.tertiary)

            Text("暂无涨分出勤记录")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)

            Button("显示全部出勤") {
                if reduceMotion {
                    onlyGain = false
                } else {
                    withAnimation(.snappy(duration: 0.22)) {
                        onlyGain = false
                    }
                }
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(accentColor)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .background(
            Color(.secondarySystemGroupedBackground),
            in: .rect(cornerRadius: 20, style: .continuous)
        )
    }
}
