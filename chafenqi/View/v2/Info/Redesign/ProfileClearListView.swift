//
//  ProfileClearListView.swift
//  chafenqi
//
//  Song completion pages: maimai (I6) and chunithm (I14) share this view.
//  Rank colors come from `ProfileDistributionPalette`, the same palette as the distribution ring.
//

import SwiftUI

/// Level data of one game, reduced to what the page needs.
private struct ProfileClearLevelData {
    let levelString: String
    let total: Int
    let gradeCounts: [Int]
    let unplayedCount: Int
    let ratios: [Double]
    let unplayedRatio: Double
    let rowsForGroup: (ProfileClearListState.Group) -> [ProfileClearRow]

    var playedCount: Int { gradeCounts.reduce(0, +) }

    static func maimai(_ level: CFQMaimaiLevelRecords.CFQMaimaiLevelRecord) -> ProfileClearLevelData {
        ProfileClearLevelData(
            levelString: level.levelString,
            total: level.count,
            gradeCounts: level.grades.map(\.count),
            unplayedCount: level.noRecordCharts.count,
            ratios: level.ratios,
            unplayedRatio: level.unplayedRatio,
            rowsForGroup: { group in
                switch group {
                case .grade(let index):
                    guard level.grades.indices.contains(index) else { return [] }
                    return ProfileClearListLogic.maimaiRows(entries: level.grades[index].songs)
                case .unplayed:
                    return ProfileClearListLogic.maimaiRows(charts: level.noRecordCharts)
                }
            }
        )
    }

    static func chunithm(_ level: CFQChunithmLevelRecords.CFQChunithmLevelRecord) -> ProfileClearLevelData {
        ProfileClearLevelData(
            levelString: level.levelString,
            total: level.count,
            gradeCounts: level.grades.map(\.count),
            unplayedCount: level.noRecordCharts.count,
            ratios: level.ratios,
            unplayedRatio: level.unplayedRatio,
            rowsForGroup: { group in
                switch group {
                case .grade(let index):
                    guard level.grades.indices.contains(index) else { return [] }
                    return ProfileClearListLogic.chunithmRows(entries: level.grades[index].songs)
                case .unplayed:
                    return ProfileClearListLogic.chunithmRows(charts: level.noRecordCharts)
                }
            }
        )
    }
}

struct ProfileClearListView: View {
    let game: ProfileGame
    let user: CFQNUser

    private let levels: [ProfileClearLevelData]
    private let dataSignature: String
    @State private var state: ProfileClearListState
    @State private var rowCache = ProfileClearRowCache()

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var theme: SongGameTheme { game == .maimai ? .maimai : .chunithm }

    init(game: ProfileGame, user: CFQNUser) {
        self.game = game
        self.user = user
        let levels: [ProfileClearLevelData]
        let signaturePrefix: String
        switch game {
        case .maimai:
            levels = user.maimai.custom.levelRecords.levels.map(ProfileClearLevelData.maimai)
            signaturePrefix = "\(user.maimai.best.count)-\(user.maimai.custom.rawRating)-\(user.maimai.custom.catalogChartCount)"
        case .chunithm:
            levels = user.chunithm.custom.levelRecords.levels.map(ProfileClearLevelData.chunithm)
            signaturePrefix = "\(user.chunithm.best.count)-\(user.chunithm.custom.b30)-\(user.chunithm.custom.n20)-\(user.chunithm.custom.catalogChartCount)"
        }
        self.levels = levels
        let levelSummary = levels
            .map { "\($0.total):\($0.gradeCounts.map(String.init).joined(separator: "/"))" }
            .joined(separator: ",")
        self.dataSignature = "\(signaturePrefix)|\(levelSummary)"
        let defaultIndex = ProfileClearListState.defaultLevelIndex(
            playedCounts: levels.map(\.playedCount),
            totalCounts: levels.map(\.total)
        )
        _state = State(initialValue: ProfileClearListState(levelIndex: defaultIndex))
    }

    var body: some View {
        Group {
            if levels.indices.contains(state.levelIndex) {
                content(levels[state.levelIndex])
            } else {
                ContentUnavailableView(
                    "暂无歌曲完成度数据",
                    systemImage: "chart.pie",
                    description: Text("请先前往「传分」完成一次完整数据上传。")
                )
            }
        }
        .navigationTitle("歌曲完成度")
        .navigationBarTitleDisplayMode(.inline)
        .background(Color(.systemGroupedBackground))
        .onChange(of: dataSignature) { _, _ in
            rowCache.removeAll()
        }
    }

    // MARK: Content

    private func content(_ level: ProfileClearLevelData) -> some View {
        let groups = state.visibleGroups(gradeCounts: level.gradeCounts, unplayedCount: level.unplayedCount)
        return VStack(spacing: 0) {
            levelStrip
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 4)
            List {
                Section {
                    summaryCard(level)
                }
                Section {
                    ForEach(groups, id: \.self) { group in
                        groupRows(group, level: level)
                    }
                    if groups.isEmpty {
                        Text("该等级暂无谱面")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .settingsListStyle()
            .listSectionSpacing(.compact)
            .contentMargins(.top, 0, for: .scrollContent)
            .scrollContentBackground(.hidden)
        }
        .profileReadableWidth()
        .background(Color(.systemGroupedBackground))
    }

    // MARK: Level strip

    private var levelStrip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 6) {
                    ForEach(Array(levels.enumerated()), id: \.offset) { index, level in
                        levelPill(index: index, title: level.levelString, isEmpty: level.total == 0)
                            .id(index)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
            }
            .onAppear {
                proxy.scrollTo(state.levelIndex, anchor: .center)
            }
            .onChange(of: state.levelIndex) { _, index in
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                    proxy.scrollTo(index, anchor: .center)
                }
            }
        }
        .sensoryFeedback(.selection, trigger: state.levelIndex)
    }

    private func levelPill(index: Int, title: String, isEmpty: Bool) -> some View {
        let selected = state.levelIndex == index
        return Button {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                state.selectLevel(index)
            }
        } label: {
            Text(title)
                .font(.subheadline.weight(.bold).monospacedDigit())
                .foregroundStyle(
                    selected
                        ? theme.primaryButtonForegroundColor(for: colorScheme)
                        : (isEmpty ? Color.secondary : Color.primary)
                )
                .padding(.horizontal, 11)
                .frame(minWidth: 44, minHeight: 32)
                .background(
                    selected ? theme.primaryColor(for: colorScheme) : Color(.secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("等级 \(title)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: Summary

    private func summaryCard(_ level: ProfileClearLevelData) -> some View {
        let segments = ProfileClearListLogic.segments(ratios: level.ratios, unplayedRatio: level.unplayedRatio)
        return VStack(alignment: .leading, spacing: 10) {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(ProfileClearListLogic.levelTitle(level.levelString))
                            .font(.system(.title, design: .rounded).weight(.bold))
                            .contentTransition(reduceMotion ? .identity : .numericText())
                        Text(ProfileClearListLogic.overviewText(played: level.playedCount, total: level.total))
                            .font(.footnote.weight(.semibold).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(ProfileClearListLogic.levelTitle(level.levelString))
                            .font(.system(.title, design: .rounded).weight(.bold))
                            .contentTransition(reduceMotion ? .identity : .numericText())
                        Spacer(minLength: 8)
                        Text(ProfileClearListLogic.overviewText(played: level.playedCount, total: level.total))
                            .font(.footnote.weight(.semibold).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }
            }
            segmentedBar(segments)
        }
        .padding(.vertical, 4)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: state.levelIndex)
    }

    private func segmentedBar(_ segments: [ProfileClearSegment]) -> some View {
        let visible = segments.filter { $0.fraction > 0 }
        return GeometryReader { proxy in
            let widths = ProfileClearListLogic.segmentWidths(
                fractions: visible.map(\.fraction),
                totalWidth: proxy.size.width,
                spacing: 1.5,
                minWidth: 2
            )
            HStack(spacing: 1.5) {
                ForEach(Array(visible.enumerated()), id: \.element.id) { index, segment in
                    Rectangle()
                        .fill(color(for: segment.colorKey))
                        .frame(width: widths[index])
                }
            }
            .frame(width: proxy.size.width, alignment: .leading)
        }
        .frame(height: 12)
        .background(Color(.tertiarySystemFill))
        .clipShape(Capsule())
        .accessibilityHidden(true)
    }

    // MARK: Groups

    /// One header row per grade followed by its song rows, all inside a single List section.
    @ViewBuilder
    private func groupRows(_ group: ProfileClearListState.Group, level: ProfileClearLevelData) -> some View {
        let collapsed = state.isCollapsed(group)
        let chip = ProfileClearListLogic.chips(gradeCounts: level.gradeCounts, unplayedCount: level.unplayedCount)
            .first { $0.group == group }
        let tint = color(for: chip?.colorKey ?? "")
        Button {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                state.toggleCollapse(group)
            }
        } label: {
            HStack(spacing: 8) {
                ProfileClearGroupBadge(
                    name: chip?.name ?? "",
                    tint: tint,
                    isUnplayed: chip?.colorKey == ProfileDistribution.unplayedColorKey
                )
                Text(ProfileClearListLogic.gradeCountText(count: chip?.count ?? 0, total: level.total))
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
                Spacer()
                Image(systemName: "chevron.down")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .rotationEffect(.degrees(collapsed ? -90 : 0))
            }
            .frame(maxWidth: .infinity, minHeight: 32)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
        .listRowBackground(Color(.secondarySystemGroupedBackground).overlay(tint.opacity(0.07)))
        .accessibilityLabel("\(chip?.name ?? "") \(chip?.count ?? 0) 谱")
        .accessibilityValue(collapsed ? "已折叠" : "已展开")

        if !collapsed {
            ForEach(rowCache.rows(levelIndex: state.levelIndex, group: group) {
                level.rowsForGroup(group)
            }) { row in
                NavigationLink {
                    SongDetailView(user: user, maiSong: row.maiSong, chuSong: row.chuSong, initialLevelIndex: row.levelIndex)
                } label: {
                    songRow(row)
                }
                .listRowInsets(EdgeInsets(top: 8, leading: 28, bottom: 8, trailing: 16))
            }
        }
    }

    @ViewBuilder
    private func songRow(_ row: ProfileClearRow) -> some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .top, spacing: 10) {
                        SongCoverView(coverURL: row.coverURL, size: 48, cornerRadius: 10, withShadow: false)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(row.title)
                                .font(.subheadline.weight(.semibold))
                                .fixedSize(horizontal: false, vertical: true)
                            RecentFlowLayout(spacing: 6, lineSpacing: 4) {
                                if let tag = row.typeTag {
                                    typeTagView(tag)
                                }
                                difficultyChip(row)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Group {
                        if let score = row.scoreText {
                            RecentFlowLayout(spacing: 8, lineSpacing: 4) {
                                Text(score)
                                    .font(.subheadline.weight(.bold).monospacedDigit())
                                if let rating = row.ratingText {
                                    Text(rating)
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                            }
                        } else {
                            Text(ProfileClearListLogic.unplayedText)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                HStack(spacing: 10) {
                    SongCoverView(coverURL: row.coverURL, size: 48, cornerRadius: 10, withShadow: false)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 5) {
                            if let tag = row.typeTag {
                                typeTagView(tag)
                            }
                            Text(row.title)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                        }
                        difficultyChip(row)
                    }
                    Spacer(minLength: 6)
                    VStack(alignment: .trailing, spacing: 2) {
                        if let score = row.scoreText {
                            Text(score)
                                .font(.subheadline.weight(.bold).monospacedDigit())
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            if let rating = row.ratingText {
                                Text(rating)
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        } else {
                            Text(ProfileClearListLogic.unplayedText)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }

    private func typeTagView(_ tag: ProfileClearTypeTag) -> some View {
        Text(tag.text)
            .font(.caption2.weight(.bold))
            .foregroundStyle(tag.isDX ? ProfileClearListLogic.dxTagForegroundRGB(for: colorScheme).swiftUIColor : Color.secondary)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(
                tag.isDX
                    ? Color.orange.opacity(colorScheme == .dark ? 0.16 : 0.12)
                    : Color(.tertiarySystemFill),
                in: Capsule()
            )
    }

    private func difficultyChip(_ row: ProfileClearRow) -> some View {
        Text(row.chipText)
            .font(.caption2.weight(.bold).monospacedDigit())
            .foregroundStyle(theme.difficultyTextColor(for: row.levelIndex, colorScheme: colorScheme))
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(theme.difficultyColor(for: row.levelIndex).opacity(0.18), in: Capsule())
    }

    private func color(for colorKey: String) -> Color {
        ProfileDistributionPalette.color(colorKey: colorKey, game: game)
    }
}


/// Capsule naming a completion group. The neutral "未游玩" group gets a fill and outline of its own because a faint
/// tint of gray disappears on dark grouped backgrounds.
struct ProfileClearGroupBadge: View {
    let name: String
    let tint: Color
    let isUnplayed: Bool

    var body: some View {
        Text(name)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.primary)
            .padding(.horizontal, 10)
            .padding(.vertical, 2)
            .background(isUnplayed ? Color(.tertiarySystemFill) : tint.opacity(0.22), in: Capsule())
            .overlay {
                if isUnplayed {
                    Capsule().strokeBorder(Color.secondary.opacity(0.45), lineWidth: 1)
                }
            }
    }
}
