//
//  RatingRedesignTests.swift
//  chafenqiTests
//

import Foundation
import Testing
@testable import chafenqi

struct RatingRedesignTests {

    // MARK: - Fixtures

    private static func makeMaiSong(
        musicId: Int,
        title: String = "Mai Song",
        type: String = "DX",
        constants: [Double] = [4.0, 7.5, 11.8, 13.8, 14.6],
        isNew: Bool = false
    ) -> MaimaiSongData {
        let basic = MaimaiSongData.MaimaiSongBasicInfo(
            title: title, artist: "Artist", genre: "POPS", bpm: 180, version: 24000, isNew: isNew
        )
        return MaimaiSongData(
            musicId: musicId, title: title, type: type, constants: constants,
            level: ["4", "7+", "11+", "13+", "14+"], charts: [], coverId: musicId, basicInfo: basic
        )
    }

    private static func makeMaiBest(
        musicId: Int,
        levelIndex: Int = 3,
        type: String = "dx",
        achievements: Double = 100.0,
        judge: String = "",
        sync: String = "",
        song: MaimaiSongData? = nil
    ) -> UserMaimaiBestScoreEntry {
        UserMaimaiBestScoreEntry(
            musicId: musicId, levelIndex: levelIndex, type: type, achievements: achievements,
            dxScore: 0, judgeStatus: judge, syncStatus: sync, lastModified: 0, associatedSong: song
        )
    }

    private static func makeChuSong(
        musicId: Int,
        title: String = "Chu Song",
        masterConstant: Double = 14.7,
        from: String = "NEW"
    ) -> ChunithmMusicData {
        let chart = { (c: Double) in ChunithmMusicData.Charts.Chart(enabled: true, constant: c, level: "14+", charter: "") }
        let we = ChunithmMusicData.Charts.WEChart(enabled: false, constant: 0, level: "", charter: nil, wetype: nil, wediff: 0)
        return ChunithmMusicData(
            musicID: musicId, title: title, artist: "Artist", genre: "ORIGINAL", bpm: 200, from: from,
            charts: .init(
                basic: chart(4), advanced: chart(8), expert: chart(12),
                master: chart(masterConstant), ultima: chart(0), worldsend: we
            )
        )
    }

    private static func makeChuBest(
        musicId: Int,
        levelIndex: Int = 3,
        score: Int = 1_004_870,
        judge: String = "",
        chain: String = "",
        song: ChunithmMusicData? = nil
    ) -> UserChunithmBestScoreEntry {
        UserChunithmBestScoreEntry(
            musicId: musicId, levelIndex: levelIndex, score: score, rankIndex: 12, clearStatus: "clear",
            judgeStatus: judge, chainStatus: chain, lastModified: 0, associatedSong: song
        )
    }

    private static func makeChuRating(
        index: Int,
        best: UserChunithmBestScoreEntry
    ) -> UserChunithmRatingListEntry {
        UserChunithmRatingListEntry(
            index: index, musicId: best.musicId, score: best.score, levelIndex: best.levelIndex,
            associatedBestEntry: best
        )
    }

    // MARK: - Task 1: single-chart rating and tips

    @Test func maimaiRatingMatchesFormula() {
        #expect(RatingAnalysisLogic.maimaiRating(constant: 14.8, achievements: 100.5) == 333)
    }

    @Test func maimaiNextGainToSSSPlus() {
        #expect(RatingAnalysisLogic.maimaiNextGain(constant: 14.8, achievements: 100.1158) == RatingGainTip(grade: "SSS+", gain: 13))
    }

    @Test func maimaiNextGainNilAtCap() {
        #expect(RatingAnalysisLogic.maimaiNextGain(constant: 14.0, achievements: 100.6) == nil)
    }

    @Test func maimaiEntryTipBeatsFloor() {
        #expect(RatingAnalysisLogic.maimaiEntryTip(constant: 13.9, achievements: 99.6258, floor: 293) == RatingGainTip(grade: "SSS", gain: 7))
    }

    @Test func maimaiEntryTipNilWhenUnreachable() {
        #expect(RatingAnalysisLogic.maimaiEntryTip(constant: 13.0, achievements: 99.0, floor: 300) == nil)
    }

    @Test func chunithmRatingMatchesExistingFormula() {
        let entry = Self.makeChuBest(musicId: 1, score: 1_004_870, song: Self.makeChuSong(musicId: 1))
        #expect(RatingAnalysisLogic.chunithmRating(constant: 14.7, score: 1_004_870) == entry.rating)
    }

    @Test func chunithmNextGainTruncates() {
        #expect(RatingAnalysisLogic.chunithmNextGain(constant: 14.7, score: 1_004_870) == RatingGainTip(grade: "SS+", gain: 0.01))
    }

    @Test func chunithmEntryTipBeatsFloor() {
        #expect(RatingAnalysisLogic.chunithmEntryTip(constant: 14.7, score: 1_004_870, floor: 16.19) == RatingGainTip(grade: "SS+", gain: 0.01))
    }

    @Test func chunithmNextGainNilAtCap() {
        #expect(RatingAnalysisLogic.chunithmNextGain(constant: 15.0, score: 1_009_500) == nil)
    }

    // MARK: - Task 1: ordering and composition bar

    @Test func boostOrderSortsByGain() {
        #expect(RatingAnalysisLogic.boostOrder(gains: [nil, 5, 13, 5]) == [2, 1, 3, 0])
    }

    @Test func boostOrderAllNil() {
        #expect(RatingAnalysisLogic.boostOrder(gains: [nil, nil, nil]) == [0, 1, 2])
    }

    @Test func compBarZeroPotential() {
        #expect(
            RatingAnalysisLogic.compBarWidths(oldSum: 900, newSum: 100, oldPotential: 0, newPotential: 0)
                == RatingCompWidths(old: 0.9, oldPotential: 0, new: 0.1, newPotential: 0)
        )
    }

    @Test func compBarMinPotential() {
        let w = RatingAnalysisLogic.compBarWidths(oldSum: 10000, newSum: 5000, oldPotential: 150, newPotential: 30)
        #expect(w.oldPotential == 0.09)
        #expect(w.newPotential == 0.09)
        #expect(abs(w.old - 0.54667) < 1e-4)
        #expect(abs(w.new - 0.27333) < 1e-4)
    }

    @Test func compBarRealPotentialAboveMin() {
        let w = RatingAnalysisLogic.compBarWidths(oldSum: 100, newSum: 100, oldPotential: 100, newPotential: 0)
        #expect(abs(w.oldPotential - 1.0 / 3) < 1e-9)
        #expect(w.newPotential == 0)
        #expect(abs(w.old - 1.0 / 3) < 1e-9)
        #expect(abs(w.new - 1.0 / 3) < 1e-9)
    }

    @Test func chunithmContribution() {
        #expect(RatingAnalysisLogic.chunithmTotalContribution(4.0) == 0.08)
    }

    @Test func columnAverageEmpty() {
        #expect(RatingAnalysisLogic.columnAverage([]) == 0)
    }

    @Test func columnAverageTruncates() {
        #expect(RatingAnalysisLogic.columnAverage([16.18, 16.19, 16.19]) == 16.18)
    }

    @Test(arguments: [
        ("FC", RatingCornerBadgeStyle.fc), ("FC+", .fc),
        ("AP", .ap), ("AJ", .ap),
        ("AP+", .apPlus), ("AJC", .apPlus),
    ])
    func cornerBadgeStyles(badge: String, expected: RatingCornerBadgeStyle) {
        #expect(RatingAnalysisLogic.cornerBadgeStyle(badge) == expected)
    }

    @Test func cornerBadgeStyleNil() {
        #expect(RatingAnalysisLogic.cornerBadgeStyle(nil) == nil)
        #expect(RatingAnalysisLogic.cornerBadgeStyle("FS") == nil)
    }

    // MARK: - Task 1: candidates

    @Test func maimaiCandidatesExcludeSliceAndVersion() {
        // Constants chosen so ratings are strictly A > B > C for the same achievements.
        let a = Self.makeMaiBest(musicId: 1, achievements: 100.5, song: Self.makeMaiSong(musicId: 1, constants: [0, 0, 0, 14.9, 0]))
        let b = Self.makeMaiBest(musicId: 2, achievements: 100.5, song: Self.makeMaiSong(musicId: 2, constants: [0, 0, 0, 14.0, 0]))
        let c = Self.makeMaiBest(musicId: 3, achievements: 100.5, song: Self.makeMaiSong(musicId: 3, constants: [0, 0, 0, 13.0, 0]))
        let d = Self.makeMaiBest(musicId: 4, achievements: 100.5, song: Self.makeMaiSong(musicId: 4, constants: [0, 0, 0, 14.5, 0], isNew: true))
        let best = [c, d, a, b]
        #expect(RatingAnalysisLogic.maimaiCandidates(best: best, slice: [a], isNew: false) == [b, c])
        #expect(RatingAnalysisLogic.maimaiCandidates(best: best, slice: [a], isNew: false, limit: 1) == [b])
        #expect(RatingAnalysisLogic.maimaiCandidates(best: best, slice: [], isNew: true) == [d])
    }

    @Test func maimaiCandidatesTieAtBoundary() {
        let constants = [0, 0, 0, 14.0, 0.0]
        let a = Self.makeMaiBest(musicId: 1, achievements: 100.5, song: Self.makeMaiSong(musicId: 1, constants: [0, 0, 0, 14.9, 0]))
        let b = Self.makeMaiBest(musicId: 2, achievements: 100.5, song: Self.makeMaiSong(musicId: 2, constants: constants))
        let c = Self.makeMaiBest(musicId: 3, achievements: 100.5, song: Self.makeMaiSong(musicId: 3, constants: constants))
        #expect(b.rating == c.rating)
        let result = RatingAnalysisLogic.maimaiCandidates(best: [c, b, a], slice: [a, b], isNew: false)
        #expect(result == [c])
    }

    @Test func chunithmNewCandidatesFilters() {
        let inN20Song = Self.makeChuSong(musicId: 1, masterConstant: 14.0, from: "X")
        let inN20 = Self.makeChuBest(musicId: 1, score: 1_000_000, song: inN20Song)
        let newList = [Self.makeChuRating(index: 0, best: inN20)]

        let hi = Self.makeChuBest(musicId: 2, score: 1_005_000, song: Self.makeChuSong(musicId: 2, masterConstant: 15.0, from: "X"))
        let lo = Self.makeChuBest(musicId: 3, score: 1_005_000, song: Self.makeChuSong(musicId: 3, masterConstant: 13.0, from: "X"))
        let otherVersion = Self.makeChuBest(musicId: 4, score: 1_005_000, song: Self.makeChuSong(musicId: 4, masterConstant: 15.4, from: "Y"))
        let ultima = Self.makeChuBest(musicId: 5, levelIndex: 5, score: 1_005_000, song: Self.makeChuSong(musicId: 5, from: "X"))
        let best = [lo, inN20, otherVersion, ultima, hi]

        let result = RatingAnalysisLogic.chunithmNewCandidates(best: best, new: newList)
        #expect(result == [hi, lo])
    }

    @Test func chunithmNewCandidatesEmptyNewList() {
        let best = [Self.makeChuBest(musicId: 2, song: Self.makeChuSong(musicId: 2))]
        #expect(RatingAnalysisLogic.chunithmNewCandidates(best: best, new: []).isEmpty)
    }
}
