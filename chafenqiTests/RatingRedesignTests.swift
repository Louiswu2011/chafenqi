//
//  RatingRedesignTests.swift
//  chafenqiTests
//

import Foundation
import Testing
import UIKit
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

    // MARK: - Task 2: row models

    private static func makeRow(rating: Double, gain: Double?, rank: Int = 1) -> RatingRowModel {
        RatingRowModel(
            id: "row-\(rank)", rank: rank, title: "T", isDX: false, levelIndex: 3, constant: 14.0,
            ratingValue: rating, ratingText: "\(Int(rating))", scoreText: "", gridScoreText: "",
            judgeBadge: nil, syncBadge: nil,
            tip: gain.map { RatingGainTip(grade: "SSS+", gain: $0) },
            coverURL: nil, maiSong: nil, chuSong: nil
        )
    }

    @Test func maimaiRowFields() {
        let song = Self.makeMaiSong(musicId: 10, title: "Hello", constants: [0, 0, 0, 14.9, 0])
        let entry = Self.makeMaiBest(musicId: 10, type: "dx", achievements: 100.5619, judge: "fcp", sync: "fsp", song: song)
        let row = RatingRowBuilder.maimai(entry, rank: 1, context: .table)
        #expect(row.isDX)
        #expect(row.title == "Hello")
        #expect(row.judgeBadge == "FC+")
        #expect(row.syncBadge == "FS+")
        #expect(row.scoreText == "100.5619%")
        #expect(row.gridScoreText == "100.5619")
        #expect(row.ratingText == "335")
        #expect(row.maiSong != nil)
        #expect(row.coverURL != nil)
    }

    @Test func maimaiRowWithoutSong() {
        let entry = Self.makeMaiBest(musicId: 11, achievements: 99.0, song: nil)
        let row = RatingRowBuilder.maimai(entry, rank: 3, context: .table)
        #expect(row.title == "")
        #expect(row.ratingText == "0")
        #expect(row.maiSong == nil)
        #expect(row.coverURL == nil)
        #expect(row.tip == nil)
    }

    @Test func chunithmRowFields() {
        let song = Self.makeChuSong(musicId: 20, masterConstant: 14.7)
        let best = Self.makeChuBest(musicId: 20, score: 1_004_870, judge: "alljustice", chain: "fullchain", song: song)
        let row = RatingRowBuilder.chunithm(Self.makeChuRating(index: 0, best: best), rank: 2, context: .table)
        #expect(row.scoreText == "1,004,870")
        #expect(row.gridScoreText == "1,004,870")
        #expect(row.judgeBadge == "AJ")
        #expect(row.syncBadge == "F.CHAIN")
        #expect(row.ratingText == "16.18")
        #expect(row.chuSong != nil)
    }

    @Test func chunithmRowWithoutSong() {
        let best = Self.makeChuBest(musicId: 21, song: nil)
        let row = RatingRowBuilder.chunithm(Self.makeChuRating(index: 0, best: best), rank: 1, context: .table)
        #expect(row.title == "")
        #expect(row.ratingText == "0.00")
        #expect(row.chuSong == nil)
    }

    @Test func chunithmBestEntryRow() {
        let song = Self.makeChuSong(musicId: 22, masterConstant: 14.7)
        let best = Self.makeChuBest(musicId: 22, score: 1_004_870, song: song)
        let row = RatingRowBuilder.chunithm(best: best, rank: 31, context: .candidate(floor: 16.19))
        #expect(row.rank == 31)
        #expect(row.tip == RatingGainTip(grade: "SS+", gain: 0.01))
    }

    @Test func candidateContextUsesEntryTip() {
        let song = Self.makeMaiSong(musicId: 12, constants: [0, 0, 0, 13.9, 0])
        let entry = Self.makeMaiBest(musicId: 12, achievements: 99.6258, song: song)
        let row = RatingRowBuilder.maimai(entry, rank: 36, context: .candidate(floor: 293))
        #expect(row.tip == RatingGainTip(grade: "SSS", gain: 7))
    }

    @Test func tableContextUsesNextGain() {
        let song = Self.makeMaiSong(musicId: 13, constants: [0, 0, 0, 14.8, 0])
        let entry = Self.makeMaiBest(musicId: 13, achievements: 100.1158, song: song)
        let row = RatingRowBuilder.maimai(entry, rank: 1, context: .table)
        #expect(row.tip == RatingGainTip(grade: "SSS+", gain: 13))
    }

    @Test func groupFloorAndPotential() {
        let group = RatingGroup(
            name: "旧曲 B35", short: "B35", cap: 3,
            rows: [
                Self.makeRow(rating: 320, gain: 13, rank: 1),
                Self.makeRow(rating: 310, gain: nil, rank: 2),
                Self.makeRow(rating: 300, gain: 5, rank: 3),
            ],
            candidates: []
        )
        #expect(group.floor == 300)
        #expect(group.sum == 930)
        #expect(group.potential == 18)
        #expect(group.isFull)
    }

    @Test func emptyGroupHasNoFloor() {
        let group = RatingGroup(name: "新曲 N20", short: "N20", cap: 20, rows: [], candidates: [])
        #expect(group.floor == nil)
        #expect(group.sum == 0)
        #expect(!group.isFull)
    }

    // MARK: - Task 3: share image cache and model

    private actor CallCounter {
        private(set) var count = 0
        func increment() { count += 1 }
    }

    private static func makeImage() -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4)).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 4, height: 4))
        }
    }

    @Test func cacheKeyChangesWithGameAndUpload() {
        let base = RatingShareImageCache.key(username: "u", isMaimai: true, latestUploadTimestamp: 1)
        #expect(base == "u|maimai|1")
        #expect(base != RatingShareImageCache.key(username: "u", isMaimai: false, latestUploadTimestamp: 1))
        #expect(base != RatingShareImageCache.key(username: "u", isMaimai: true, latestUploadTimestamp: 2))
        #expect(RatingShareImageCache.key(username: "u", isMaimai: false, latestUploadTimestamp: 1) == "u|chunithm|1")
    }

    @MainActor
    @Test func cacheHitSkipsFetch() async {
        let cache = RatingShareImageCache()
        cache.store(Self.makeImage(), for: "k")
        let counter = CallCounter()
        let model = RatingShareModel(cacheKey: "k", cache: cache) {
            await counter.increment()
            return nil
        }
        await model.start()
        guard case .ready = model.phase else {
            Issue.record("expected ready, got \(model.phase)")
            return
        }
        #expect(model.isFromCache)
        #expect(await counter.count == 0)
    }

    @MainActor
    @Test func failureIsNotCached() async {
        let cache = RatingShareImageCache()
        let model = RatingShareModel(cacheKey: "k", cache: cache) { nil }
        await model.start()
        #expect(model.phase == .failed)
        #expect(cache.image(for: "k") == nil)
    }

    @MainActor
    @Test func successIsCached() async {
        let cache = RatingShareImageCache()
        let image = Self.makeImage()
        let model = RatingShareModel(cacheKey: "k", cache: cache) { image }
        await model.start()
        guard case .ready = model.phase else {
            Issue.record("expected ready, got \(model.phase)")
            return
        }
        #expect(!model.isFromCache)
        #expect(cache.image(for: "k") != nil)
    }

    @MainActor
    @Test func slowPhaseAppears() async {
        let cache = RatingShareImageCache()
        let image = Self.makeImage()
        let model = RatingShareModel(cacheKey: "k", cache: cache, slowAfter: .milliseconds(20)) {
            try? await Task.sleep(for: .milliseconds(600))
            return image
        }
        let run = Task { await model.start() }
        var sawSlow = false
        for _ in 0..<200 {
            if model.phase == .slow { sawSlow = true; break }
            try? await Task.sleep(for: .milliseconds(10))
        }
        await run.value
        #expect(sawSlow)
        guard case .ready = model.phase else {
            Issue.record("expected ready, got \(model.phase)")
            return
        }
    }

    @MainActor
    @Test func retryAfterFailure() async {
        let cache = RatingShareImageCache()
        let image = Self.makeImage()
        let counter = CallCounter()
        let model = RatingShareModel(cacheKey: "k", cache: cache) {
            await counter.increment()
            return await counter.count == 1 ? nil : image
        }
        await model.start()
        #expect(model.phase == .failed)
        await model.start(force: true)
        guard case .ready = model.phase else {
            Issue.record("expected ready, got \(model.phase)")
            return
        }
        #expect(cache.image(for: "k") != nil)
    }
}

struct RatingBoostTransitionTests {
    @Test func enablingMovesRowsBeforeShowingTips() {
        let steps = RatingBoostTransition.steps(enabling: true, reduceMotion: false)
        #expect(steps == [
            .init(target: .isBoost, value: true, delay: 0, duration: 0.35),
            .init(target: .showsBoostTips, value: true, delay: 0.55, duration: 0.2)
        ])
    }

    @Test func disablingHidesTipsBeforeMovingRows() {
        let steps = RatingBoostTransition.steps(enabling: false, reduceMotion: false)
        #expect(steps == [
            .init(target: .showsBoostTips, value: false, delay: 0, duration: 0.2),
            .init(target: .isBoost, value: false, delay: 0.2, duration: 0.35)
        ])
    }

    @Test func reduceMotionSwitchesBothAtOnceWithoutAnimation() {
        for enabling in [true, false] {
            let steps = RatingBoostTransition.steps(enabling: enabling, reduceMotion: true)
            #expect(steps.count == 2)
            #expect(steps.allSatisfy { $0.delay == 0 && $0.duration == 0 && $0.value == enabling })
            #expect(Set(steps.map(\.target)) == [.isBoost, .showsBoostTips])
        }
    }
}
