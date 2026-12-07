//
//  PlayerProfileClearListTests.swift
//  chafenqiTests
//
//  Batch D: song completion pages (I6 maimai, I14 chunithm) display logic.
//

import Foundation
import CoreGraphics
import SwiftUI
import Testing
@testable import chafenqi

@Suite("Clear list texts")
struct ProfileClearListTextTests {
    @Test func overviewText() {
        #expect(ProfileClearListLogic.overviewText(played: 84, total: 96) == "已玩 84 / 96 谱 · 87.5%")
        #expect(ProfileClearListLogic.overviewText(played: 0, total: 0) == "已玩 0 / 0 谱 · 0.0%")
        #expect(ProfileClearListLogic.overviewText(played: 1_234, total: 1_234) == "已玩 1,234 / 1,234 谱 · 100.0%")
    }

    @Test func gradeCountText() {
        #expect(ProfileClearListLogic.gradeCountText(count: 12, total: 96) == "12 / 96")
    }

    @Test func levelTitle() {
        #expect(ProfileClearListLogic.levelTitle("14+") == "Lv.14+")
    }

    @Test func scoreTexts() {
        #expect(ProfileClearListLogic.maimaiScoreText(100.624) == "100.6240%")
        #expect(ProfileClearListLogic.chunithmScoreText(1_009_420) == "1,009,420")
    }

    @Test func ratingTextsAreNotAbbreviated() {
        #expect(ProfileClearListLogic.ratingText(maimai: 322) == "Rating 322")
        #expect(ProfileClearListLogic.ratingText(chunithm: 16.449) == "Rating 16.45")
        #expect(ProfileClearListLogic.ratingText(chunithm: 0) == "Rating 0.00")
    }

    @Test func difficultyChip() {
        #expect(ProfileClearListLogic.difficultyChipText(game: .maimai, levelIndex: 3, constant: 14.3, levelString: "14") == "MAS 14.3")
        #expect(ProfileClearListLogic.difficultyChipText(game: .maimai, levelIndex: 4, constant: 13.9, levelString: "13+") == "Re:M 13.9")
        #expect(ProfileClearListLogic.difficultyChipText(game: .chunithm, levelIndex: 4, constant: 14.8, levelString: "14+") == "ULT 14.8")
        // No constant known: fall back to the level string.
        #expect(ProfileClearListLogic.difficultyChipText(game: .chunithm, levelIndex: 3, constant: 0, levelString: "14+") == "MAS 14+")
    }

    @Test func typeTag() {
        #expect(ProfileClearListLogic.typeTag(maimaiType: "dx")?.text == "DX")
        #expect(ProfileClearListLogic.typeTag(maimaiType: "DX")?.isDX == true)
        #expect(ProfileClearListLogic.typeTag(maimaiType: "sd")?.text == "标准")
        #expect(ProfileClearListLogic.typeTag(maimaiType: "sd")?.isDX == false)
        #expect(ProfileClearListLogic.typeTag(maimaiType: "") == nil)
    }
}

@Suite("Clear list segments")
struct ProfileClearListSegmentTests {
    @Test func segmentsAppendUnplayedAndSumToOne() {
        let ratios = [0.25, 0.25, 0, 0, 0, 0, 0]
        let segments = ProfileClearListLogic.segments(ratios: ratios, unplayedRatio: 0.5)
        #expect(segments.count == 8)
        #expect(segments.map(\.name) == ["SSS+", "SSS", "SS+", "SS", "S+", "S", "其他", "未游玩"])
        #expect(segments[0].colorKey == "rank-0")
        #expect(segments.last?.colorKey == ProfileDistribution.unplayedColorKey)
        #expect(ProfileFixtures.approx(segments.reduce(0) { $0 + $1.fraction }, 1))
    }

    @Test func segmentsOfEmptyLevelAreZero() {
        let segments = ProfileClearListLogic.segments(ratios: [], unplayedRatio: 0)
        #expect(segments.allSatisfy { $0.fraction == 0 })
    }

    @Test func chipsListNonEmptyGroupsOnly() {
        let chips = ProfileClearListLogic.chips(gradeCounts: [3, 0, 2, 0, 0, 0, 0], unplayedCount: 4)
        #expect(chips.map(\.name) == ["SSS+", "SS+", "未游玩"])
        #expect(chips.map(\.count) == [3, 2, 4])
        #expect(chips[0].group == .grade(0))
        #expect(chips[2].group == .unplayed)
    }

    @Test func segmentWidthsPreserveLastUnplayedSegmentWithoutOverflow() {
        // 8 non-zero segments on 320pt width with 1.5pt spacing and 2pt minWidth:
        // Previously 7 * 1.5 + minWidths overflowed and clipped the trailing "未游玩" segment.
        let fractions = [0.002, 0.002, 0.002, 0.002, 0.002, 0.002, 0.002, 0.986]
        let spacing: CGFloat = 1.5
        let minWidth: CGFloat = 2
        let totalWidth: CGFloat = 320
        let widths = ProfileClearListLogic.segmentWidths(
            fractions: fractions,
            totalWidth: totalWidth,
            spacing: spacing,
            minWidth: minWidth
        )
        #expect(widths.count == 8)
        #expect(widths.allSatisfy { $0 >= minWidth })
        let trailingUnplayed = widths[7]
        #expect(trailingUnplayed > 280)
        let totalOccupied = widths.reduce(0, +) + CGFloat(widths.count - 1) * spacing
        #expect(totalOccupied <= totalWidth)
        #expect(ProfileFixtures.approx(Double(totalOccupied), Double(totalWidth), tolerance: 1e-6))
    }

    @Test func segmentWidthsNormalizeWhenMinWidthsExceedAvailableSpace() {
        let fractions = Array(repeating: 1.0 / 8.0, count: 8)
        let spacing: CGFloat = 1.5
        let totalWidth: CGFloat = 20 // 7 * 1.5 = 10.5 spacing -> only 9.5 left (< 8 * 2)
        let widths = ProfileClearListLogic.segmentWidths(
            fractions: fractions,
            totalWidth: totalWidth,
            spacing: spacing,
            minWidth: 2
        )
        #expect(widths.count == 8)
        #expect(widths.allSatisfy { $0 > 0 })
        let totalOccupied = widths.reduce(0, +) + CGFloat(widths.count - 1) * spacing
        #expect(totalOccupied <= totalWidth)
    }

    @Test func segmentWidthsIgnoreZeroFractionsAndEmptyInputs() {
        #expect(ProfileClearListLogic.segmentWidths(fractions: [], totalWidth: 320, spacing: 1.5, minWidth: 2).isEmpty)
        #expect(ProfileClearListLogic.segmentWidths(fractions: [0.5, 0.5], totalWidth: 0, spacing: 1.5, minWidth: 2) == [0, 0])

        let withZeros = ProfileClearListLogic.segmentWidths(
            fractions: [0.4, 0, 0.6],
            totalWidth: 101.5,
            spacing: 1.5,
            minWidth: 2
        )
        #expect(withZeros.count == 3)
        #expect(withZeros[1] == 0)
        #expect(ProfileFixtures.approx(Double(withZeros[0]), 40, tolerance: 1e-6))
        #expect(ProfileFixtures.approx(Double(withZeros[2]), 60, tolerance: 1e-6))
    }

    @Test func dxTagLightForegroundMeetsWCAGAA() {
        let lightDX = ProfileClearListLogic.dxTagForegroundRGB(for: .light)
        #expect(lightDX == SongRGBColor(hex: 0xB45309))
        #expect(lightDX.contrastRatio(with: .white) >= 4.5)
        let orange = SongRGBColor(red255: 255, green255: 149, blue255: 0)
        let tintBg = SongRGBColor(
            r: 0.88 + 0.12 * orange.r,
            g: 0.88 + 0.12 * orange.g,
            b: 0.88 + 0.12 * orange.b
        )
        #expect(lightDX.contrastRatio(with: tintBg) >= 4.5)
    }
}

@Suite("Clear list rows")
struct ProfileClearListRowTests {
    @Test func maimaiPlayedRow() {
        let song = ProfileFixtures.maiSong(7, type: "dx", levels: ["3", "6", "10", "14", ""])
        let entry = ProfileFixtures.maiBest(song, levelIndex: 3, achievements: 100.624)
        let row = ProfileClearListLogic.maimaiRow(entry: entry)!
        #expect(row.title == "Song 7")
        #expect(row.levelIndex == 3)
        #expect(row.typeTag?.text == "DX")
        // fixture constants are index + 1.0
        #expect(row.chipText == "MAS 4.0")
        #expect(row.scoreText == "100.6240%")
        #expect(row.ratingText?.hasPrefix("Rating ") == true)
        #expect(row.maiSong?.musicId == 7)
        #expect(row.chuSong == nil)
    }

    @Test func maimaiUnplayedRow() {
        let song = ProfileFixtures.maiSong(8, type: "sd", levels: ["3", "6", "10", "14", ""])
        let row = ProfileClearListLogic.maimaiRow(chart: CFQMaimaiChartRef(song: song, levelIndex: 2))
        #expect(row.typeTag?.text == "标准")
        #expect(row.scoreText == nil)
        #expect(row.ratingText == nil)
        #expect(row.chipText == "EXP 3.0")
        #expect(row.levelIndex == 2)
    }

    @Test func chunithmRows() {
        let song = ProfileFixtures.chuSong(5, levels: ["3", "6", "10", "14", "14+"])
        let entry = ProfileFixtures.chuBest(song, levelIndex: 4, score: 1_009_420)
        let played = ProfileClearListLogic.chunithmRow(entry: entry)!
        #expect(played.typeTag == nil)
        #expect(played.scoreText == "1,009,420")
        #expect(played.ratingText?.hasPrefix("Rating ") == true)
        #expect(played.chipText == "ULT 10.0")
        #expect(played.chuSong?.musicID == 5)

        let unplayed = ProfileClearListLogic.chunithmRow(chart: CFQChunithmChartRef(song: song, levelIndex: 3))
        #expect(unplayed.scoreText == nil)
        #expect(unplayed.ratingText == nil)
        #expect(unplayed.chipText == "MAS 10.0")
    }

    @Test func entryWithoutSongProducesNoRow() {
        let song = ProfileFixtures.maiSong(1, levels: ["3"])
        let entry = ProfileFixtures.maiBest(song, levelIndex: 0, achievements: 90)
        var orphan = entry
        orphan.associatedSong = nil
        #expect(ProfileClearListLogic.maimaiRow(entry: orphan) == nil)
    }

    @Test func sameSongTwoChartsGetDistinctIDs() {
        let song = ProfileFixtures.maiSong(9, levels: ["10", "10", "10", "10", ""])
        let a = ProfileClearListLogic.maimaiRow(chart: CFQMaimaiChartRef(song: song, levelIndex: 2))
        let b = ProfileClearListLogic.maimaiRow(chart: CFQMaimaiChartRef(song: song, levelIndex: 3))
        #expect(a.id != b.id)
    }

    @Test func playedRowsSortByScoreDescending() {
        let s1 = ProfileFixtures.maiSong(1, levels: ["10"])
        let s2 = ProfileFixtures.maiSong(2, levels: ["10"])
        let s3 = ProfileFixtures.maiSong(3, levels: ["10"])
        let rows = ProfileClearListLogic.maimaiRows(entries: [
            ProfileFixtures.maiBest(s1, levelIndex: 0, achievements: 99.0),
            ProfileFixtures.maiBest(s2, levelIndex: 0, achievements: 100.9),
            ProfileFixtures.maiBest(s3, levelIndex: 0, achievements: 100.2),
        ])
        #expect(rows.map(\.title) == ["Song 2", "Song 3", "Song 1"])
    }

    @Test func unplayedRowsSortByConstantDescending() {
        // fixture constants are index + 1.0, so a higher levelIndex means a higher constant
        let song = ProfileFixtures.maiSong(4, levels: ["10", "10", "10", "10"])
        let rows = ProfileClearListLogic.maimaiRows(charts: [
            CFQMaimaiChartRef(song: song, levelIndex: 1),
            CFQMaimaiChartRef(song: song, levelIndex: 3),
            CFQMaimaiChartRef(song: song, levelIndex: 2),
        ])
        #expect(rows.map(\.levelIndex) == [3, 2, 1])
    }

    @Test func chunithmRowsSortByScoreDescending() {
        let a = ProfileFixtures.chuSong(1, levels: ["", "", "", "10", ""])
        let b = ProfileFixtures.chuSong(2, levels: ["", "", "", "10", ""])
        let rows = ProfileClearListLogic.chunithmRows(entries: [
            ProfileFixtures.chuBest(a, levelIndex: 3, score: 1_000_100),
            ProfileFixtures.chuBest(b, levelIndex: 3, score: 1_005_000),
        ])
        #expect(rows.map(\.title) == ["Chu 2", "Chu 1"])
    }
}

@Suite("Clear list row cache (PP25)")
struct ProfileClearRowCacheTests {
    @Test func cacheHitsReuseRowsAndIsolateGroupsAndLevels() {
        let cache = ProfileClearRowCache()
        let song1 = ProfileFixtures.maiSong(1, levels: ["13", "13+"])
        let song2 = ProfileFixtures.maiSong(2, levels: ["13", "13+"])
        var buildCalls: [String] = []

        let rowsA = cache.rows(levelIndex: 10, group: .grade(0)) {
            buildCalls.append("10-g0")
            return ProfileClearListLogic.maimaiRows(entries: [
                ProfileFixtures.maiBest(song1, levelIndex: 0, achievements: 100.7),
            ])
        }
        #expect(rowsA.map(\.title) == ["Song 1"])
        #expect(buildCalls == ["10-g0"])
        #expect(cache.count == 1)

        // Repeated access (e.g. toggling another group's fold or filter) reuses cached rows.
        let rowsARepeat = cache.rows(levelIndex: 10, group: .grade(0)) {
            buildCalls.append("10-g0-again")
            return []
        }
        #expect(rowsARepeat.map(\.title) == ["Song 1"])
        #expect(buildCalls == ["10-g0"])

        // Different group on same level builds independently without invalidating grade(0).
        let rowsUnplayed = cache.rows(levelIndex: 10, group: .unplayed) {
            buildCalls.append("10-unplayed")
            return ProfileClearListLogic.maimaiRows(charts: [
                CFQMaimaiChartRef(song: song2, levelIndex: 0),
            ])
        }
        #expect(rowsUnplayed.map(\.title) == ["Song 2"])
        #expect(buildCalls == ["10-g0", "10-unplayed"])
        #expect(cache.count == 2)
        #expect(cache.cachedRows(levelIndex: 10, group: .grade(0))?.map(\.title) == ["Song 1"])

        // Different level builds independently and preserves level 10 entries.
        let rowsLevel11 = cache.rows(levelIndex: 11, group: .grade(0)) {
            buildCalls.append("11-g0")
            return ProfileClearListLogic.maimaiRows(entries: [
                ProfileFixtures.maiBest(song2, levelIndex: 1, achievements: 100.8),
            ])
        }
        #expect(rowsLevel11.map(\.title) == ["Song 2"])
        #expect(buildCalls == ["10-g0", "10-unplayed", "11-g0"])
        #expect(cache.cachedRows(levelIndex: 10, group: .grade(0))?.map(\.title) == ["Song 1"])

        // Clearing cache forces rebuild on next access.
        cache.removeAll()
        #expect(cache.count == 0)
        #expect(cache.cachedRows(levelIndex: 10, group: .grade(0)) == nil)
        _ = cache.rows(levelIndex: 10, group: .grade(0)) {
            buildCalls.append("10-g0-rebuilt")
            return []
        }
        #expect(buildCalls == ["10-g0", "10-unplayed", "11-g0", "10-g0-rebuilt"])
    }
}
