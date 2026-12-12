//
//  SongItemView.swift
//  chafenqi
//
//  Pure value-driven song row aligned with iOS 17 insetGrouped list design.
//

import SwiftUI

struct SongItemView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @ScaledMetric(relativeTo: .caption2) private var chipMinWidth: CGFloat = 28
    @ScaledMetric(relativeTo: .caption2) private var chipMinHeight: CGFloat = 20
    @ScaledMetric(relativeTo: .caption2) private var tagFontSize: CGFloat = 10

    let user: CFQNUser
    private let maiSong: MaimaiSongData?
    private let chuSong: ChunithmMusicData?
    private let theme: SongGameTheme
    private let coverURL: URL
    private let title: String
    private let artist: String
    private let chartTypeTag: SongListChartTypeTag?
    private let difficultyBadges: [SongListDifficultyBadge]
    private let specialBadgeText: String?
    private let highlightedDifficultyIndex: Int?
    private let detailInitialLevelIndex: Int?
    private let metric: SongListRowMetric?
    private let gradeBadgeText: String?
    private let isLoved: Bool
    private let showsConstant: Bool

    init(
        user: CFQNUser,
        maiSong: MaimaiSongData? = nil,
        chuSong: ChunithmMusicData? = nil,
        duplicateTitles: Set<String>? = nil,
        filterOption: SongListFilterOptions = SongListFilterOptions(),
        bestScoresByDiff: [Int: SongListBestSummary]? = nil,
        isLoved: Bool? = nil,
        versionTitle: String? = nil,
        showsConstant: Bool = false
    ) {
        self.user = user
        self.showsConstant = showsConstant
        self.maiSong = maiSong
        self.chuSong = chuSong

        if let song = maiSong {
            self.theme = .maimai
            self.coverURL = MaimaiDataGrabber.getSongCoverUrl(coverId: song.coverId)
            self.title = song.title
            self.artist = song.basicInfo.artist

            let resolvedDuplicates: Set<String>
            if let duplicateTitles {
                resolvedDuplicates = duplicateTitles
            } else {
                resolvedDuplicates = SongListFilter.duplicateTitles(in: user.data.maimai.songlist)
            }
            self.chartTypeTag = SongListLogic.maimaiChartTypeTag(for: song, duplicateTitles: resolvedDuplicates)
            self.specialBadgeText = SongListLogic.maimaiSpecialBadgeText(for: song)
            self.difficultyBadges = self.specialBadgeText == nil
                ? SongListLogic.maimaiDifficultyBadges(for: song)
                : []

            let isSpecial = self.specialBadgeText != nil
            let chartExists = SongListFilter.maimaiChartExists(song, levelIndex: filterOption.sortDifficulty)
            self.highlightedDifficultyIndex = isSpecial
                ? nil : SongListLogic.highlightedDifficultyIndex(option: filterOption)
            self.detailInitialLevelIndex = isSpecial
                ? nil : SongListLogic.detailInitialLevelIndex(option: filterOption, chartExists: chartExists)

            let resolvedBest: SongListBestSummary?
            if let bestScoresByDiff {
                resolvedBest = bestScoresByDiff[filterOption.sortDifficulty]
            } else if filterOption.sortEnabled, filterOption.sortBy == .score,
                      let entry = user.maimai.best.first(where: {
                          ($0.associatedSong?.musicId ?? $0.musicId) == song.musicId &&
                          $0.levelIndex == filterOption.sortDifficulty
                      }) {
                resolvedBest = SongListBestSummary.maimai(achievements: entry.achievements, grade: entry.rateString)
            } else {
                resolvedBest = nil
            }

            let constant = song.constants[orNil: filterOption.sortDifficulty] ?? 0.0
            let resolvedVersionTitle: String?
            if let versionTitle {
                resolvedVersionTitle = versionTitle
            } else if filterOption.sortEnabled, filterOption.sortBy == .release {
                resolvedVersionTitle = user.data.maimai.versionList.first {
                    $0.version / 100 == song.basicInfo.version / 100
                }?.title
            } else {
                resolvedVersionTitle = nil
            }
            self.metric = isSpecial ? nil : SongListLogic.rowMetric(
                option: filterOption,
                bestSummary: resolvedBest,
                constant: constant,
                bpm: song.basicInfo.bpm,
                chartExists: chartExists,
                releaseVersionTitle: resolvedVersionTitle
            )
            self.gradeBadgeText = isSpecial || !chartExists
                ? nil : SongListLogic.rowGradeBadgeText(option: filterOption, bestSummary: resolvedBest)
            if let isLoved {
                self.isLoved = isLoved
            } else {
                self.isLoved = SongListLogic.buildFavSet(favList: user.remoteOptions.maimaiFavList)
                    .contains(String(song.musicId))
            }
        } else if let song = chuSong {
            self.theme = .chunithm
            self.coverURL = ChunithmDataGrabber.getSongCoverUrl(musicId: String(song.musicID))
            self.title = song.title
            self.artist = song.artist
            self.chartTypeTag = nil
            self.specialBadgeText = SongListLogic.chunithmSpecialBadgeText(for: song)
            self.difficultyBadges = self.specialBadgeText == nil
                ? SongListLogic.chunithmDifficultyBadges(for: song)
                : []

            let isSpecial = self.specialBadgeText != nil
            let chartExists = SongListFilter.chunithmChartExists(song, levelIndex: filterOption.sortDifficulty)
            self.highlightedDifficultyIndex = isSpecial
                ? nil : SongListLogic.highlightedDifficultyIndex(option: filterOption)
            self.detailInitialLevelIndex = isSpecial
                ? nil : SongListLogic.detailInitialLevelIndex(option: filterOption, chartExists: chartExists)

            let resolvedBest: SongListBestSummary?
            if let bestScoresByDiff {
                resolvedBest = bestScoresByDiff[filterOption.sortDifficulty]
            } else if filterOption.sortEnabled, filterOption.sortBy == .score,
                      let entry = user.chunithm.best.first(where: {
                          ($0.associatedSong?.musicID ?? $0.musicId) == song.musicID &&
                          $0.levelIndex == filterOption.sortDifficulty
                      }) {
                resolvedBest = SongListBestSummary.chunithm(score: entry.score, grade: entry.grade)
            } else {
                resolvedBest = nil
            }

            let constant = SongDifficultyOption.chunithmChartInfo(for: song, levelIndex: filterOption.sortDifficulty).constant
            self.metric = isSpecial ? nil : SongListLogic.rowMetric(
                option: filterOption,
                bestSummary: resolvedBest,
                constant: constant,
                bpm: song.bpm,
                chartExists: chartExists,
                releaseVersionTitle: versionTitle ?? song.from
            )
            self.gradeBadgeText = isSpecial || !chartExists
                ? nil : SongListLogic.rowGradeBadgeText(option: filterOption, bestSummary: resolvedBest)
            if let isLoved {
                self.isLoved = isLoved
            } else {
                self.isLoved = SongListLogic.buildFavSet(favList: user.remoteOptions.chunithmFavList)
                    .contains(String(song.musicID))
            }
        } else {
            self.theme = .chunithm
            self.coverURL = URL(string: "http://127.0.0.1")!
            self.title = ""
            self.artist = ""
            self.chartTypeTag = nil
            self.difficultyBadges = []
            self.specialBadgeText = nil
            self.highlightedDifficultyIndex = nil
            self.detailInitialLevelIndex = nil
            self.metric = nil
            self.gradeBadgeText = nil
            self.isLoved = false
        }
    }

    var body: some View {
        NavigationLink {
            destinationView
        } label: {
            rowContent
        }
    }

    @ViewBuilder
    private var destinationView: some View {
        if let song = chuSong {
            SongDetailView(user: user, chuSong: song, initialLevelIndex: detailInitialLevelIndex)
        } else if let song = maiSong {
            SongDetailView(user: user, maiSong: song, initialLevelIndex: detailInitialLevelIndex)
        }
    }

    private var rowContent: some View {
        HStack(spacing: 12) {
            coverView

            VStack(alignment: .leading, spacing: 4) {
                topTitleRow
                artistMetricRow
                levelsRow
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }

    private var coverView: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return SongCoverView(
            coverURL: coverURL,
            size: 54,
            cornerRadius: 12,
            withShadow: false
        )
        .clipShape(shape)
        .overlay(
            shape.strokeBorder(
                colorScheme == .dark
                    ? Color.white.opacity(0.14)
                    : Color.black.opacity(0.08),
                lineWidth: 0.5
            )
        )
    }

    /// Title comes first: when the row is too narrow the type tag, heart and grade badge give way
    /// (in that order of importance reversed) before the title is truncated.
    private var topTitleRow: some View {
        ViewThatFits(in: .horizontal) {
            titleRow(showTag: true, showHeart: true, showGrade: true)
            titleRow(showTag: true, showHeart: true, showGrade: false)
            titleRow(showTag: false, showHeart: true, showGrade: false)
            titleRow(showTag: false, showHeart: false, showGrade: false)
        }
    }

    private func titleRow(showTag: Bool, showHeart: Bool, showGrade: Bool) -> some View {
        HStack(spacing: 5) {
            if showTag, let chartTypeTag {
                Text(chartTypeTag.text)
                    .font(.system(size: tagFontSize, weight: .bold))
                    .foregroundStyle(
                        chartTypeTag.isDX
                            ? SongGameTheme.maimai.primaryColor(for: colorScheme)
                            : .secondary
                    )
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(
                        Capsule().fill(
                            chartTypeTag.isDX
                                ? SongGameTheme.maimai.softTintColor(for: colorScheme)
                                : Color(.tertiarySystemFill)
                        )
                    )
                    .fixedSize()
            }

            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)

            Spacer(minLength: 4)

            if showHeart, isLoved {
                Image(systemName: "heart.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.red)
                    .accessibilityLabel("已喜爱")
                    .fixedSize()
            }

            if showGrade, let gradeBadgeText {
                RecentRowCompactGradeBadge(grade: gradeBadgeText)
            }
        }
    }

    private var artistMetricRow: some View {
        HStack(spacing: 8) {
            Text(artist)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Spacer(minLength: 4)

            if let metric {
                Text(metric.text)
                    .font(.caption.weight(metric.isMuted ? .medium : .semibold).monospacedDigit())
                    .foregroundStyle(metric.isMuted ? Color(.tertiaryLabel) : .secondary)
                    .lineLimit(1)
                    .fixedSize()
            }
        }
    }

    @ViewBuilder
    private var levelsRow: some View {
        if let specialBadgeText {
            let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
            Text(specialBadgeText)
                .font(.caption2.weight(.bold))
                .foregroundStyle(.primary)
                .padding(.horizontal, 7)
                .frame(minHeight: chipMinHeight)
                .background(shape.fill(Color(.tertiarySystemFill)))
                .overlay(shape.strokeBorder(Color(.separator), lineWidth: 0.75))
                .lineLimit(1)
                .padding(.top, 2)
        } else if !difficultyBadges.isEmpty {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    ScrollView(.horizontal, showsIndicators: false) {
                        difficultyStripContent
                    }
                } else {
                    difficultyStripContent
                }
            }
            .padding(.top, 2)
        }
    }

    private var difficultyStripContent: some View {
        HStack(spacing: 4) {
            ForEach(difficultyBadges) { badge in
                let isHighlighted = highlightedDifficultyIndex == badge.levelIndex
                let baseColor = theme.difficultyColor(for: badge.levelIndex)
                let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)

                Text(badge.displayText(showsConstant: showsConstant))
                    .font(.caption2.weight(.bold).monospacedDigit())
                    .contentTransition(.numericText())
                    .foregroundStyle(
                        isHighlighted
                            ? theme.difficultySolidForegroundColor(for: badge.levelIndex)
                            : theme.difficultyTextColor(for: badge.levelIndex, colorScheme: colorScheme)
                    )
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .padding(.horizontal, 5)
                    .frame(minWidth: chipMinWidth, minHeight: chipMinHeight)
                    .background(
                        shape.fill(
                            isHighlighted
                                ? baseColor
                                : baseColor.opacity(colorScheme == .dark ? 0.22 : 0.15)
                        )
                    )
            }
        }
    }
}

struct SongItemView_Previews: PreviewProvider {
    static var previews: some View {
        List {
            SongItemView(user: CFQNUser())
        }
    }
}
