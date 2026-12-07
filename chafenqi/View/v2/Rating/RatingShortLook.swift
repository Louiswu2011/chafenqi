//
//  RatingShortLook.swift
//  chafenqi
//
//  Interactive 50-slot Rating spectrum card (H5) with scrub/tap selection and focused chart row.
//

import SwiftUI

struct RatingShortLook: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ObservedObject var user: CFQNUser
    let items: [HomeRatingSpectrumItem]
    let isMaimai: Bool

    @State private var selectedIndex: Int = 0

    private var oldItems: [HomeRatingSpectrumItem] {
        items.filter { $0.slice == .old }
    }

    private var newItems: [HomeRatingSpectrumItem] {
        items.filter { $0.slice == .new }
    }

    private var clampedIndex: Int {
        guard !items.isEmpty else { return 0 }
        return min(max(selectedIndex, 0), items.count - 1)
    }

    private var theme: SongGameTheme {
        SongGameTheme(isMaimai: isMaimai)
    }

    private func sliceColor(for slice: HomeRatingSlice) -> Color {
        HomeRatingSpectrumLogic.barColor(for: slice, isMaimai: isMaimai, colorScheme: colorScheme).swiftUIColor
    }

    var body: some View {
        let selected = items[clampedIndex]
        let oldCount = oldItems.count
        let newCount = newItems.count
        let minVal = items.map(\.ratingValue).min() ?? 0
        let maxVal = items.map(\.ratingValue).max() ?? 0

        VStack(alignment: .leading, spacing: 0) {
            RatingSpectrumHeader(
                selectedSlice: selected.slice,
                selectedRank: selected.rank,
                isMaimai: isMaimai,
                hasOld: oldCount > 0,
                hasNew: newCount > 0,
                indicatorColor: sliceColor(for: selected.slice),
                onSelectSlice: { target in
                    if let targetIndex = HomeRatingSpectrumLogic.sliceStartIndex(
                        for: target,
                        oldCount: oldCount,
                        newCount: newCount
                    ) {
                        selectedIndex = targetIndex
                    }
                }
            )
            .padding(EdgeInsets(top: 13, leading: 14, bottom: 8, trailing: 14))

            VStack(spacing: 6) {
                RatingSpectrumBarTrack(
                    oldItems: oldItems,
                    newItems: newItems,
                    selectedIndex: clampedIndex,
                    minRating: minVal,
                    maxRating: maxVal,
                    oldColor: sliceColor(for: .old),
                    newColor: sliceColor(for: .new),
                    onScrubRatio: { ratio in
                        let next = HomeRatingSpectrumLogic.index(forRatio: ratio, count: items.count)
                        if next != selectedIndex {
                            selectedIndex = next
                        }
                    }
                )
                .sensoryFeedback(.selection, trigger: clampedIndex)
                .animation(reduceMotion ? nil : .snappy(duration: 0.14), value: clampedIndex)

                HStack {
                    Text(leftAxisLabel(oldCount: oldCount))
                    Spacer()
                    Text(rightAxisLabel(oldCount: oldCount, newCount: newCount))
                }
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.tertiary)
            }
            .padding(EdgeInsets(top: 6, leading: 14, bottom: 10, trailing: 14))

            Color(.separator)
                .frame(height: 0.5)

            RatingFocusedSongRow(
                user: user,
                item: selected,
                theme: theme,
                accentColor: sliceColor(for: selected.slice)
            )
            .padding(.vertical, 11)
            .padding(.horizontal, 14)

            Color(.separator)
                .frame(height: 0.5)

            Text(HomeRatingSpectrumLogic.floorSummary(items: items, isMaimai: isMaimai))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.vertical, 8)
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.tertiarySystemFill).opacity(0.42))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(.rect(cornerRadius: 20, style: .continuous))
        .onChange(of: isMaimai) { _, _ in
            selectedIndex = 0
        }
        .onChange(of: items.count) { _, newCount in
            if selectedIndex >= newCount {
                selectedIndex = 0
            }
        }
    }

    private func leftAxisLabel(oldCount: Int) -> String {
        if oldCount > 0 {
            return isMaimai ? "旧曲 B35 #1" : "Best 30 #1"
        }
        return isMaimai ? "新曲 B15 #1" : "New 20 #1"
    }

    private func rightAxisLabel(oldCount: Int, newCount: Int) -> String {
        if newCount > 0 {
            return isMaimai ? "新曲 B15 #\(newCount)" : "New 20 #\(newCount)"
        }
        return isMaimai ? "旧曲 B35 #\(oldCount)" : "Best 30 #\(oldCount)"
    }
}

private struct RatingSpectrumHeader: View {
    @Environment(\.colorScheme) private var colorScheme

    let selectedSlice: HomeRatingSlice
    let selectedRank: Int
    let isMaimai: Bool
    let hasOld: Bool
    let hasNew: Bool
    let indicatorColor: Color
    let onSelectSlice: (HomeRatingSlice) -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            HStack(spacing: 7) {
                Circle()
                    .fill(indicatorColor)
                    .frame(width: 8, height: 8)

                Text("\(HomeRatingSpectrumLogic.sliceTitle(for: selectedSlice, isMaimai: isMaimai)) #\(selectedRank)")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.primary)
                    .contentTransition(.numericText())
            }

            Spacer(minLength: 8)

            HStack(spacing: 2) {
                segmentButton(title: "旧曲", slice: .old, isEnabled: hasOld)
                segmentButton(title: "新曲", slice: .new, isEnabled: hasNew)
            }
            .padding(2.5)
            .background(Color(.tertiarySystemFill), in: Capsule())
        }
    }

    private func segmentButton(title: String, slice: HomeRatingSlice, isEnabled: Bool) -> some View {
        let isSelected = selectedSlice == slice
        return Button {
            onSelectSlice(slice)
        } label: {
            Text(title)
                .font(.caption.weight(isSelected ? .semibold : .medium))
                .foregroundStyle(isSelected ? .primary : .secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background {
                    if isSelected {
                        Capsule()
                            .fill(Color(.secondarySystemGroupedBackground))
                            .shadow(
                                color: Color.black.opacity(colorScheme == .dark ? 0.25 : 0.08),
                                radius: 2,
                                x: 0,
                                y: 1
                            )
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.45)
    }
}

private struct RatingSpectrumBarTrack: View {
    let oldItems: [HomeRatingSpectrumItem]
    let newItems: [HomeRatingSpectrumItem]
    let selectedIndex: Int
    let minRating: Double
    let maxRating: Double
    let oldColor: Color
    let newColor: Color
    let onScrubRatio: (Double) -> Void

    var body: some View {
        GeometryReader { proxy in
            HStack(alignment: .bottom, spacing: 0) {
                if !oldItems.isEmpty {
                    HStack(alignment: .bottom, spacing: 2) {
                        ForEach(Array(oldItems.enumerated()), id: \.element.id) { index, item in
                            barView(item: item, globalIndex: index, color: oldColor)
                        }
                    }
                }

                if !oldItems.isEmpty && !newItems.isEmpty {
                    Color(.separator)
                        .frame(width: 1, height: 36)
                        .padding(.horizontal, 2)
                }

                if !newItems.isEmpty {
                    let offsetBase = oldItems.count
                    HStack(alignment: .bottom, spacing: 2) {
                        ForEach(Array(newItems.enumerated()), id: \.element.id) { offset, item in
                            barView(item: item, globalIndex: offsetBase + offset, color: newColor)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let width = max(proxy.size.width, 1)
                        onScrubRatio(Double(value.location.x / width))
                    }
            )
        }
        .frame(height: 64)
    }

    private func barView(item: HomeRatingSpectrumItem, globalIndex: Int, color: Color) -> some View {
        let ratio = HomeRatingSpectrumLogic.normalizedBarHeight(
            value: item.ratingValue,
            min: minRating,
            max: maxRating
        )
        let isSelected = globalIndex == selectedIndex
        return RoundedRectangle(cornerRadius: 2, style: .continuous)
            .fill(color.opacity(isSelected ? 1.0 : 0.36))
            .frame(maxWidth: .infinity)
            .frame(height: max(8, CGFloat(ratio) * 64))
    }
}

private struct RatingFocusedSongRow: View {
    @ObservedObject var user: CFQNUser
    let item: HomeRatingSpectrumItem
    let theme: SongGameTheme
    let accentColor: Color

    var body: some View {
        if item.maimaiSong != nil || item.chunithmSong != nil {
            NavigationLink {
                SongDetailView(
                    user: user,
                    maiSong: item.maimaiSong,
                    chuSong: item.chunithmSong,
                    initialLevelIndex: item.levelIndex
                )
            } label: {
                rowContent(showsChevron: true)
            }
            .buttonStyle(.plain)
        } else {
            rowContent(showsChevron: false)
        }
    }

    private func rowContent(showsChevron: Bool) -> some View {
        HStack(spacing: 12) {
            SongCoverView(
                coverURL: item.coverURL,
                size: 48,
                cornerRadius: 11,
                withShadow: false
            )

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    if item.showDuplicateDXBadge {
                        HomeDuplicateDXBadge()
                    }

                    Text(item.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                }

                HStack(spacing: 6) {
                    Text("\(item.difficultyShortText) \(item.constantText)")
                        .font(.caption2.weight(.bold).monospacedDigit())
                        .foregroundStyle(theme.difficultySolidForegroundColor(for: item.levelIndex))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            theme.difficultyColor(for: item.levelIndex),
                            in: Capsule()
                        )
                        .fixedSize()

                    Text(item.scoreText)
                        .font(.caption.weight(.medium).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    if !item.gradeText.isEmpty {
                        Text(item.gradeText)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 6) {
                VStack(alignment: .trailing, spacing: 1) {
                    Text(item.ratingText)
                        .font(.title3.weight(.bold).monospacedDigit())
                        .foregroundStyle(accentColor)
                        .contentTransition(.numericText())
                        .lineLimit(1)

                    Text("Rating")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }

                if showsChevron {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }
            .fixedSize(horizontal: true, vertical: false)
        }
        .contentShape(.rect)
    }
}

#Preview {
    let sample = HomeRatingSpectrumItem(
        id: "old-1",
        slice: .old,
        rank: 1,
        musicId: 834,
        title: "PANDORA PARADOXXX",
        coverURL: nil,
        showDuplicateDXBadge: true,
        levelIndex: 3,
        difficultyShortText: "MAS",
        constantText: "14.8",
        scoreText: "100.7124%",
        gradeText: "SSS+",
        ratingValue: 332,
        ratingText: "332",
        maimaiSong: nil,
        chunithmSong: nil
    )

    NavigationStack {
        RatingShortLook(user: CFQNUser(), items: [sample], isMaimai: true)
            .padding()
            .background(Color(.systemGroupedBackground))
    }
}
