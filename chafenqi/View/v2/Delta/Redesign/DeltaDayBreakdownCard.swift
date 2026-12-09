//
//  DeltaDayBreakdownCard.swift
//  chafenqi
//

import SwiftUI

/// D4 interactive grade distribution bar, legend filter chips, and achievement highlight strip.
struct DeltaDayBreakdownCard: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let breakdown: DeltaDayBreakdown
    let theme: SongGameTheme
    @Binding var highlightedGrade: String?

    private var activeHighlight: String? {
        guard let highlightedGrade,
              breakdown.nonZeroBuckets.contains(where: { $0.grade == highlightedGrade }) else {
            return nil
        }
        return highlightedGrade
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                Text("当日成绩分布")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.primary)

                Spacer(minLength: 8)

                Text(breakdown.summaryText(highlightedGrade: activeHighlight))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }

            if !breakdown.nonZeroBuckets.isEmpty {
                GeometryReader { proxy in
                    let buckets = breakdown.nonZeroBuckets
                    let totalSpacing = CGFloat(max(0, buckets.count - 1)) * 2
                    let usableWidth = max(0, proxy.size.width - totalSpacing)

                    HStack(spacing: 2) {
                        ForEach(buckets) { bucket in
                            let isDimmed = activeHighlight != nil && activeHighlight != bucket.grade
                            Button {
                                toggleGrade(bucket.grade)
                            } label: {
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .fill(DeltaDayBreakdownLogic.segmentColor(for: bucket.colorIndex, colorScheme: colorScheme))
                                    .opacity(isDimmed ? 0.28 : 1.0)
                                    .frame(width: max(4, usableWidth * CGFloat(bucket.ratio)))
                                    .frame(maxHeight: .infinity)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(bucket.grade) \(bucket.count) 曲，占比 \(bucket.percentageText)")
                        }
                    }
                }
                .frame(height: 11)
                .clipShape(Capsule())
                .background(Color(.tertiarySystemFill), in: Capsule())

                SponsorFlowLayout(spacing: 6) {
                    ForEach(breakdown.nonZeroBuckets) { bucket in
                        let isSelected = activeHighlight == bucket.grade
                        Button {
                            toggleGrade(bucket.grade)
                        } label: {
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(DeltaDayBreakdownLogic.segmentColor(for: bucket.colorIndex, colorScheme: colorScheme))
                                    .frame(width: 7, height: 7)

                                Text(bucket.grade)
                                    .foregroundStyle(isSelected ? theme.primaryColor(for: colorScheme) : .primary)

                                Text("\(bucket.count)")
                                    .foregroundStyle(isSelected ? theme.primaryColor(for: colorScheme) : .secondary)
                            }
                            .font(.caption2.weight(.semibold).monospacedDigit())
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(
                                isSelected ? theme.softTintColor(for: colorScheme) : Color(.tertiarySystemFill),
                                in: Capsule()
                            )
                            .overlay {
                                if isSelected {
                                    Capsule()
                                        .strokeBorder(theme.primaryColor(for: colorScheme), lineWidth: 0.8)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if !breakdown.achievementBadges.isEmpty {
                Color(.separator)
                    .frame(height: 0.5)

                SponsorFlowLayout(spacing: 6) {
                    ForEach(breakdown.achievementBadges) { badge in
                        achievementBadgeView(badge)
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(
            Color(.secondarySystemGroupedBackground),
            in: .rect(cornerRadius: 20, style: .continuous)
        )
        .sensoryFeedback(.selection, trigger: highlightedGrade)
        .animation(reduceMotion ? nil : .snappy(duration: 0.18), value: highlightedGrade)
    }

    private func toggleGrade(_ grade: String) {
        highlightedGrade = (highlightedGrade == grade) ? nil : grade
    }

    @ViewBuilder
    private func achievementBadgeView(_ badge: DeltaAchievementBadge) -> some View {
        let colors = achievementColors(for: badge.kind)
        HStack(spacing: 4) {
            if badge.kind == .newRecord {
                Image(systemName: "sparkles")
                    .font(.system(size: 10, weight: .bold))
            }
            Text(badge.text)
                .font(.caption2.weight(.bold).monospacedDigit())
        }
        .foregroundStyle(colors.foreground)
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .background(colors.background, in: Capsule())
    }

    private func achievementColors(for kind: DeltaAchievementKind) -> (foreground: Color, background: Color) {
        switch kind {
        case .newRecord:
            return colorScheme == .dark
                ? (SongRGBColor(hex: 0xFFD147).swiftUIColor, SongRGBColor(hex: 0xFFD147).swiftUIColor.opacity(0.18))
                : (SongRGBColor(hex: 0x9A5B00).swiftUIColor, SongRGBColor(hex: 0xEBA800).swiftUIColor.opacity(0.16))
        case .apOrAj:
            return colorScheme == .dark
                ? (SongRGBColor(hex: 0xFF9F38).swiftUIColor, SongRGBColor(hex: 0xF58220).swiftUIColor.opacity(0.22))
                : (SongRGBColor(hex: 0xC65D00).swiftUIColor, SongRGBColor(hex: 0xF58220).swiftUIColor.opacity(0.16))
        case .fc:
            return (
                DeltaSemanticPalette.foregroundColor(for: .up, colorScheme: colorScheme),
                DeltaSemanticPalette.backgroundColor(for: .up, colorScheme: colorScheme)
            )
        case .fsOrFdx:
            return colorScheme == .dark
                ? (SongRGBColor(hex: 0x4CD9C9).swiftUIColor, SongRGBColor(hex: 0x14AEA0).swiftUIColor.opacity(0.22))
                : (SongRGBColor(hex: 0x0F857B).swiftUIColor, SongRGBColor(hex: 0x14AEA0).swiftUIColor.opacity(0.16))
        }
    }
}

#Preview {
    @Previewable @State var selectedGrade: String? = nil
    let breakdown = DeltaDayBreakdown(
        isMaimai: true,
        totalCount: 16,
        allBuckets: [
            DeltaGradeBucket(grade: "SSS+", count: 5, ratio: 5.0 / 16.0, percentageText: "31.3%", colorIndex: 0),
            DeltaGradeBucket(grade: "SSS", count: 6, ratio: 6.0 / 16.0, percentageText: "37.5%", colorIndex: 1),
            DeltaGradeBucket(grade: "SS+", count: 3, ratio: 3.0 / 16.0, percentageText: "18.8%", colorIndex: 2),
            DeltaGradeBucket(grade: "SS", count: 2, ratio: 2.0 / 16.0, percentageText: "12.5%", colorIndex: 3),
        ],
        nonZeroBuckets: [
            DeltaGradeBucket(grade: "SSS+", count: 5, ratio: 5.0 / 16.0, percentageText: "31.3%", colorIndex: 0),
            DeltaGradeBucket(grade: "SSS", count: 6, ratio: 6.0 / 16.0, percentageText: "37.5%", colorIndex: 1),
            DeltaGradeBucket(grade: "SS+", count: 3, ratio: 3.0 / 16.0, percentageText: "18.8%", colorIndex: 2),
            DeltaGradeBucket(grade: "SS", count: 2, ratio: 2.0 / 16.0, percentageText: "12.5%", colorIndex: 3),
        ],
        newCount: 3,
        apOrAjCount: 2,
        fcCount: 5,
        fsOrFdxCount: 4,
        achievementBadges: [
            DeltaAchievementBadge(kind: .newRecord, text: "NEW ×3", count: 3),
            DeltaAchievementBadge(kind: .apOrAj, text: "AP ×2", count: 2),
            DeltaAchievementBadge(kind: .fc, text: "FC ×5", count: 5),
            DeltaAchievementBadge(kind: .fsOrFdx, text: "FS/FDX ×4", count: 4),
        ]
    )
    return DeltaDayBreakdownCard(
        breakdown: breakdown,
        theme: .maimai,
        highlightedGrade: $selectedGrade
    )
    .padding()
    .background(Color(.systemGroupedBackground))
}
