//
//  PlayerProfileDataTests.swift
//  chafenqiTests
//
//  Batch A: chunithm score buckets, per-chart level records, Custom decoding.
//

import Foundation
import Testing
@testable import chafenqi

// MARK: - A1 score buckets

@Suite("Chunithm score buckets")
struct ChunithmScoreBucketsTests {
    @Test(arguments: [
        (1_010_000, 0), (1_009_000, 0), (1_008_999, 1), (1_007_500, 1), (1_007_499, 2),
        (1_005_000, 2), (1_004_999, 3), (1_000_000, 3), (999_999, 4), (990_000, 4),
        (989_999, 5), (975_000, 5), (974_999, 6), (0, 6),
    ])
    func rankIndexBoundaries(score: Int, expected: Int) {
        #expect(ChunithmScoreBuckets.rankIndex(score: score) == expected)
    }

    @Test(arguments: [
        (1_010_000, "alljustice", "clear", 0),
        (1_010_000, "", "notclear", 0),
        (1_009_000, "alljustice", "notclear", 1),
        (1_009_000, "ALLJUSTICE", "clear", 1),
        (1_005_000, "fullcombo", "notclear", 2),
        (1_005_000, "FullCombo", "clear", 2),
        (1_005_000, "", "clear", 3),
        (990_000, "none", "", 3),
        (900_000, "", "notclear", 4),
        (900_000, "none", " NOTCLEAR ", 4),
    ])
    func statusIndexWithClearStatus(score: Int, judge: String, clear: String, expected: Int) {
        #expect(ChunithmScoreBuckets.statusIndex(score: score, judgeStatus: judge, clearStatus: clear) == expected)
    }

    @Test func statusNamesIncludeNotClear() {
        #expect(ChunithmScoreBuckets.statusNames == ["AJC", "AJ", "FC", "Clear", "未通关"])
    }

    @Test func countersTallyEveryBestEntry() {
        let song = ProfileFixtures.chuSong(1, levels: ["", "", "", "13", ""])
        let best = [
            ProfileFixtures.chuBest(song, levelIndex: 3, score: 1_010_000, judgeStatus: "alljustice"),
            ProfileFixtures.chuBest(song, levelIndex: 3, score: 1_009_500, judgeStatus: "alljustice"),
            ProfileFixtures.chuBest(song, levelIndex: 3, score: 1_006_000, judgeStatus: "fullcombo"),
            ProfileFixtures.chuBest(song, levelIndex: 3, score: 980_000, clearStatus: "clear"),
            ProfileFixtures.chuBest(song, levelIndex: 3, score: 900_000, clearStatus: "notclear"),
        ]
        let counters = ChunithmScoreBuckets.counters(for: best)
        #expect(counters.rank == [2, 0, 1, 0, 0, 1, 1])
        #expect(counters.status == [1, 1, 1, 1, 1])
    }

    @Test func countersOfEmptyBestAreZeroFilled() {
        let counters = ChunithmScoreBuckets.counters(for: [])
        #expect(counters.rank == Array(repeating: 0, count: 7))
        #expect(counters.status == Array(repeating: 0, count: 5))
    }

    @Test func customInitFillsCounters() {
        let song = ProfileFixtures.chuSong(1, levels: ["", "", "10", "13", ""])
        let best = [
            ProfileFixtures.chuBest(song, levelIndex: 3, score: 1_010_000, judgeStatus: "alljustice"),
            ProfileFixtures.chuBest(song, levelIndex: 2, score: 976_000),
        ]
        let ratingEntry = UserChunithmRatingListEntry(
            index: 0, musicId: 1, score: 1_010_000, levelIndex: 3, associatedBestEntry: nil
        )
        let custom = CFQNUser.Chunithm.Custom(
            rating: UserChunithmRatingList(best: [ratingEntry], new: [ratingEntry], candidate: []),
            recent: [ProfileFixtures.chuRecent(song, timestamp: 1_700_000_000)],
            best: best,
            list: [song],
            delta: []
        )
        #expect(custom.rankCounter == [1, 0, 0, 0, 0, 1, 0])
        #expect(custom.statusCounter == [1, 0, 0, 1, 0])
    }
}

// MARK: - Custom Codable compatibility

@Suite("Chunithm Custom decoding")
struct ChunithmCustomDecodingTests {
    private func strippedJSON(removing keys: [String]) throws -> Data {
        let data = try JSONEncoder().encode(CFQNUser.Chunithm.Custom())
        var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        for key in keys { object.removeValue(forKey: key) }
        return try JSONSerialization.data(withJSONObject: object)
    }

    @Test func roundTripKeepsCounters() throws {
        var custom = CFQNUser.Chunithm.Custom()
        custom.rankCounter = [1, 2, 3, 4, 5, 6, 7]
        custom.statusCounter = [4, 3, 2, 1, 5]
        let decoded = try JSONDecoder().decode(CFQNUser.Chunithm.Custom.self, from: JSONEncoder().encode(custom))
        #expect(decoded.rankCounter == [1, 2, 3, 4, 5, 6, 7])
        #expect(decoded.statusCounter == [4, 3, 2, 1, 5])
    }

    @Test func oldCacheWithoutNewFieldsStillDecodes() throws {
        let data = try strippedJSON(removing: ["rankCounter", "statusCounter", "catalogChartCount"])
        let decoded = try JSONDecoder().decode(CFQNUser.Chunithm.Custom.self, from: data)
        #expect(decoded.rankCounter == Array(repeating: 0, count: 7))
        #expect(decoded.statusCounter == Array(repeating: 0, count: 5))
        #expect(decoded.catalogChartCount == 0)
    }

    @Test func maimaiCustomOldCacheWithoutCatalogChartCountStillDecodes() throws {
        let data = try JSONEncoder().encode(CFQNUser.Maimai.Custom())
        var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object.removeValue(forKey: "catalogChartCount")
        let stripped = try JSONSerialization.data(withJSONObject: object)
        let decoded = try JSONDecoder().decode(CFQNUser.Maimai.Custom.self, from: stripped)
        #expect(decoded.catalogChartCount == 0)
        #expect(decoded.rankCounter == Array(repeating: 0, count: 7))
        #expect(decoded.statusCounter == Array(repeating: 0, count: 5))

        let emptyDecoded = try JSONDecoder().decode(CFQNUser.Maimai.Custom.self, from: Data("{}".utf8))
        #expect(emptyDecoded.rawRating == 0)
        #expect(emptyDecoded.catalogChartCount == 0)
    }

    @Test func legacyFourElementStatusCounterPadsToFive() throws {
        let legacy = #"{"statusCounter":[4,3,2,1]}"#
        let decoded = try JSONDecoder().decode(CFQNUser.Chunithm.Custom.self, from: Data(legacy.utf8))
        #expect(decoded.statusCounter == [4, 3, 2, 1, 0])
    }

    @Test func emptyObjectDecodesToDefaults() throws {
        let decoded = try JSONDecoder().decode(CFQNUser.Chunithm.Custom.self, from: Data("{}".utf8))
        #expect(decoded.b30 == 0)
        #expect(decoded.rankCounter.count == 7)
        #expect(decoded.levelRecords.levels.isEmpty)
    }

    @Test func legacyLevelRecordsWithOnlyOldKeysStillDecode() throws {
        let maimaiLegacy = #"{"count":3,"levelString":"13","grades":[],"noRecordSongs":[],"ratios":[]}"#
        let maimai = try JSONDecoder().decode(
            CFQMaimaiLevelRecords.CFQMaimaiLevelRecord.self, from: Data(maimaiLegacy.utf8)
        )
        #expect(maimai.count == 3)
        #expect(maimai.noRecordCharts.isEmpty)

        let chunithmLegacy = #"{"count":0,"levelString":"13","noRecordSongs":[],"ratios":[]}"#
        let chunithm = try JSONDecoder().decode(
            CFQChunithmLevelRecords.CFQChunithmLevelRecord.self, from: Data(chunithmLegacy.utf8)
        )
        #expect(chunithm.levelString == "13")
        #expect(chunithm.grades.isEmpty)
        #expect(chunithm.noRecordCharts.isEmpty)
    }
}

// MARK: - A2 per-chart level records

@Suite("Maimai level records are per chart")
struct MaimaiLevelRecordsPerChartTests {
    private func level(_ records: CFQMaimaiLevelRecords, _ name: String) -> CFQMaimaiLevelRecords.CFQMaimaiLevelRecord {
        records.levels[CFQMaimaiLevelRecords.maiLevelStrings.firstIndex(of: name)!]
    }

    @Test func levelTableKeeps23EntriesWithout15Plus() {
        let strings = CFQMaimaiLevelRecords.maiLevelStrings
        #expect(strings.count == 23)
        #expect(!strings.contains("15+"))
        #expect(strings.last == "15")
    }

    @Test func twoChartsOfSameSongAtSameLevelBothCount() {
        let song = ProfileFixtures.maiSong(1, levels: ["12", "12", "13", "13", "13"])
        let records = CFQMaimaiLevelRecords(
            songs: [song],
            best: [ProfileFixtures.maiBest(song, levelIndex: 2, achievements: 100.7)]
        )
        let l13 = level(records, "13")
        #expect(l13.count == 3)
        #expect(l13.grades.map(\.count).reduce(0, +) == 1)
        #expect(l13.noRecordCharts.map(\.levelIndex) == [3, 4])
        #expect(l13.noRecordCharts.allSatisfy { $0.song.musicId == 1 })
        #expect(level(records, "12").count == 2)
        #expect(level(records, "12").noRecordCharts.map(\.levelIndex) == [0, 1])
    }

    @Test func standardAndDXSharingCoverStayIndependent() {
        let sd = ProfileFixtures.maiSong(104, coverId: 104, type: "standard", levels: ["8", "9+", "11+", "12+"])
        let dx = ProfileFixtures.maiSong(10104, coverId: 104, type: "dx", levels: ["8", "9+", "11+", "12+"])
        let records = CFQMaimaiLevelRecords(
            songs: [sd, dx],
            best: [ProfileFixtures.maiBest(sd, levelIndex: 3, achievements: 99.6)]
        )
        let l12p = level(records, "12+")
        #expect(l12p.count == 2)
        #expect(l12p.noRecordCharts.map(\.song.musicId) == [10104])
    }

    @Test func countGradesAndUnplayedAgree() {
        let a = ProfileFixtures.maiSong(1, levels: ["13", "13", "13", "13"])
        let b = ProfileFixtures.maiSong(2, levels: ["13", "13"])
        let best = [
            ProfileFixtures.maiBest(a, levelIndex: 0, achievements: 100.6),
            ProfileFixtures.maiBest(a, levelIndex: 1, achievements: 100.2),
            ProfileFixtures.maiBest(b, levelIndex: 1, achievements: 50.0),
        ]
        let l13 = level(CFQMaimaiLevelRecords(songs: [a, b], best: best), "13")
        #expect(l13.count == 6)
        #expect(l13.grades.map(\.count) == [1, 1, 0, 0, 0, 0, 1])
        #expect(l13.noRecordCharts.count == 3)
        #expect(l13.grades.map(\.count).reduce(0, +) + l13.noRecordCharts.count == l13.count)
        #expect(l13.playedCount == 3)
        let total = l13.ratios.reduce(0, +) + l13.unplayedRatio
        #expect(ProfileFixtures.approx(total, 1))
    }

    @Test func gradeBoundaries() {
        let song = ProfileFixtures.maiSong(1, levels: ["13"])
        let others = (2...11).map { ProfileFixtures.maiSong($0, levels: ["13"]) }
        let values: [Double] = [101.0, 100.5, 100.4999, 100.0, 99.9999, 99.5, 99.0, 97.0, 96.9999, 0.0]
        let songs = [song] + others
        let best = zip(songs, values).map { ProfileFixtures.maiBest($0, levelIndex: 0, achievements: $1) }
        let l13 = level(CFQMaimaiLevelRecords(songs: songs, best: best), "13")
        // 101.0 & 100.5 -> 0 ; 100.4999 & 100.0 -> 1 ; 99.9999 & 99.5 -> 2 ; 99.0 -> 3 ; 97.0 -> 5 ; 96.9999 & 0 -> 6
        #expect(l13.grades.map(\.count) == [2, 2, 2, 1, 0, 1, 2])
    }

    @Test func emptyLevelHasZeroRatiosNotNaN() {
        let records = CFQMaimaiLevelRecords(songs: [], best: [])
        let l15 = level(records, "15")
        #expect(l15.count == 0)
        #expect(l15.ratios.allSatisfy { $0 == 0 })
        #expect(l15.unplayedRatio == 0)
    }

    @Test func entriesForChartsOutsideTheSongListAreIgnored() {
        let listed = ProfileFixtures.maiSong(1, levels: ["13"])
        let orphan = ProfileFixtures.maiSong(2, levels: ["13"])
        let records = CFQMaimaiLevelRecords(
            songs: [listed],
            best: [ProfileFixtures.maiBest(orphan, levelIndex: 0, achievements: 100.7)]
        )
        let l13 = level(records, "13")
        #expect(l13.count == 1)
        #expect(l13.playedCount == 0)
        #expect(l13.noRecordCharts.count == 1)
    }

    @Test func codableRoundTripKeepsChartRefs() throws {
        let song = ProfileFixtures.maiSong(1, levels: ["13", "13"])
        let records = CFQMaimaiLevelRecords(
            songs: [song],
            best: [ProfileFixtures.maiBest(song, levelIndex: 0, achievements: 100.7)]
        )
        let decoded = try JSONDecoder().decode(CFQMaimaiLevelRecords.self, from: JSONEncoder().encode(records))
        let l13 = level(decoded, "13")
        #expect(l13.noRecordCharts.map(\.levelIndex) == [1])
        #expect(l13.count == 2)
    }
}

@Suite("Chunithm level records are per chart")
struct ChunithmLevelRecordsPerChartTests {
    private func level(_ records: CFQChunithmLevelRecords, _ name: String) -> CFQChunithmLevelRecords.CFQChunithmLevelRecord {
        records.levels[CFQChunithmLevelRecords.chuLevelStrings.firstIndex(of: name)!]
    }

    @Test func levelTableHas24EntriesEndingWith15Plus() {
        let strings = CFQChunithmLevelRecords.chuLevelStrings
        #expect(strings.count == 24)
        #expect(strings.suffix(3) == ["14+", "15", "15+"])
        #expect(strings.firstIndex(of: "7+") == strings.firstIndex(of: "7")! + 1)
        // Shared table used by maimai must stay untouched.
        #expect(CFQMaimaiLevelRecords.maiLevelStrings.count == 23)
        #expect(CFQChunithmLevelRecords(songs: [], best: []).levels.count == 24)
    }

    @Test func fifteenPlusChartsLandInTheLastBucket() {
        let song = ProfileFixtures.chuSong(1, levels: ["", "", "", "15+", ""])
        let records = CFQChunithmLevelRecords(songs: [song], best: [])
        let last = records.levels[23]
        #expect(last.levelString == "15+")
        #expect(last.count == 1)
        #expect(last.noRecordCharts.map(\.levelIndex) == [3])
    }

    @Test func twoChartsOfSameSongAtSameLevelBothCount() {
        let song = ProfileFixtures.chuSong(1, levels: ["5", "8", "13", "13", "13"])
        let best = [
            ProfileFixtures.chuBest(song, levelIndex: 2, score: 1_008_000),
            ProfileFixtures.chuBest(song, levelIndex: 3, score: 1_009_000),
        ]
        let l13 = level(CFQChunithmLevelRecords(songs: [song], best: best), "13")
        #expect(l13.count == 3)
        #expect(l13.grades.map(\.count).reduce(0, +) == 2)
        #expect(l13.noRecordCharts.map(\.levelIndex) == [4])
        #expect(l13.noRecordCharts.first?.song.musicID == 1)
    }

    @Test func gradeBoundariesFollowScoreBuckets() {
        let scores = [1_010_000, 1_009_000, 1_008_999, 1_007_500, 1_005_000, 1_000_000, 990_000, 975_000, 974_999, 0]
        let songs = scores.indices.map { ProfileFixtures.chuSong($0 + 1, levels: ["", "", "", "13", ""]) }
        let best = zip(songs, scores).map { ProfileFixtures.chuBest($0, levelIndex: 3, score: $1) }
        let l13 = level(CFQChunithmLevelRecords(songs: songs, best: best), "13")
        #expect(l13.grades.map(\.count) == [2, 2, 1, 1, 1, 1, 2])
        #expect(l13.grades[0].songs.count == 2)
        #expect(l13.noRecordCharts.isEmpty)
    }

    @Test func countGradesAndUnplayedAgreeAndRatiosSumToOne() {
        let a = ProfileFixtures.chuSong(1, levels: ["13", "13", "13", "13", "13"])
        let b = ProfileFixtures.chuSong(2, levels: ["", "", "", "13", ""])
        let best = [
            ProfileFixtures.chuBest(a, levelIndex: 0, score: 1_009_500),
            ProfileFixtures.chuBest(a, levelIndex: 4, score: 980_000),
            ProfileFixtures.chuBest(b, levelIndex: 3, score: 800_000),
        ]
        let l13 = level(CFQChunithmLevelRecords(songs: [a, b], best: best), "13")
        #expect(l13.count == 6)
        #expect(l13.playedCount == 3)
        #expect(l13.noRecordCharts.count == 3)
        #expect(l13.grades.map(\.count).reduce(0, +) + l13.noRecordCharts.count == l13.count)
        #expect(ProfileFixtures.approx(l13.ratios.reduce(0, +) + l13.unplayedRatio, 1))
        #expect(ProfileFixtures.approx(l13.unplayedRatio, 0.5))
    }

    @Test func worldsEndAndOutOfRangeEntriesAreIgnored() {
        let song = ProfileFixtures.chuSong(1, levels: ["4", "7", "10", "13", "14"], worldsEndEnabled: true)
        let best = [
            ProfileFixtures.chuBest(song, levelIndex: 5),
            ProfileFixtures.chuBest(song, levelIndex: -1),
            ProfileFixtures.chuBest(song, levelIndex: 99),
            ProfileFixtures.chuBest(nil, musicId: 999, levelIndex: 3),
        ]
        let records = CFQChunithmLevelRecords(songs: [song], best: best)
        #expect(records.levels.map(\.playedCount).reduce(0, +) == 0)
        #expect(records.levels.map(\.count).reduce(0, +) == 5)
    }

    @Test func emptyLevelHasZeroRatios() {
        let l15 = level(CFQChunithmLevelRecords(songs: [], best: []), "15")
        #expect(l15.count == 0)
        #expect(l15.grades.count == 7)
        #expect(l15.ratios == Array(repeating: 0, count: 7))
        #expect(l15.unplayedRatio == 0)
    }

    @Test func codableRoundTripKeepsGradesAndChartRefs() throws {
        let song = ProfileFixtures.chuSong(1, levels: ["", "", "13", "13", ""])
        let records = CFQChunithmLevelRecords(
            songs: [song],
            best: [ProfileFixtures.chuBest(song, levelIndex: 2, score: 1_009_100)]
        )
        let decoded = try JSONDecoder().decode(CFQChunithmLevelRecords.self, from: JSONEncoder().encode(records))
        let l13 = level(decoded, "13")
        #expect(l13.grades.first?.count == 1)
        #expect(l13.noRecordCharts.map(\.levelIndex) == [3])
    }

    @Test func disabledChartWithNonEmptyLevelIsExcluded() {
        var song = ProfileFixtures.chuSong(1, levels: ["4", "7", "10", "13", ""])
        song.charts.advanced.enabled = false
        let best = [
            ProfileFixtures.chuBest(song, levelIndex: 1, score: 1_009_500),
            ProfileFixtures.chuBest(song, levelIndex: 3, score: 1_008_000),
        ]
        let records = CFQChunithmLevelRecords(songs: [song], best: best)
        let l7 = level(records, "7")
        #expect(l7.count == 0)
        #expect(l7.playedCount == 0)
        #expect(records.levels.map(\.count).reduce(0, +) == 3)
        #expect(records.levels.map(\.playedCount).reduce(0, +) == 1)
    }
}

@Suite("Custom decoupling and chart reconciliation (PP2 & PP3)")
struct CustomDecouplingAndReconciliationTests {
    @Test func maimaiCustomBuildsStatsAndLevelRecordsWithoutRecent() {
        let pastSong = ProfileFixtures.maiSong(1, levels: ["13", "", "", "14", ""], isNew: false)
        let newSong = ProfileFixtures.maiSong(2, levels: ["", "", "", "13+", ""], isNew: true)
        let best = [
            ProfileFixtures.maiBest(pastSong, levelIndex: 3, achievements: 100.7, judgeStatus: "app"),
            ProfileFixtures.maiBest(newSong, levelIndex: 3, achievements: 100.2, judgeStatus: "fc"),
        ]

        let custom = CFQNUser.Maimai.Custom(orig: best, recent: [], infos: [], list: [pastSong, newSong])
        #expect(custom.pastRating > 0)
        #expect(custom.currentRating > 0)
        #expect(custom.rawRating == custom.pastRating + custom.currentRating)
        #expect(custom.rankCounter == [1, 1, 0, 0, 0, 0, 0])
        #expect(custom.statusCounter == [1, 0, 0, 1, 0])
        #expect(custom.levelRecords.levels.count == 23)
        #expect(custom.catalogChartCount == 3)
        #expect(custom.levelRecords.levels.map(\.count).reduce(0, +) == 3)
        #expect(custom.levelRecords.levels.map(\.playedCount).reduce(0, +) == 2)
    }

    @Test func maimaiCustomBuildsCatalogLevelRecordsWithEmptyScores() {
        let song = ProfileFixtures.maiSong(1, levels: ["12", "13", "", "", ""])
        let custom = CFQNUser.Maimai.Custom(orig: [], recent: [], infos: [], list: [song])
        #expect(custom.levelRecords.levels.count == 23)
        #expect(custom.catalogChartCount == 2)
        #expect(custom.levelRecords.levels.map(\.count).reduce(0, +) == 2)
        #expect(custom.levelRecords.levels.map(\.playedCount).reduce(0, +) == 0)
        #expect(custom.levelList == ["12", "13"])
    }

    @Test func maimaiCustomFallsBackToOrigWhenCatalogEmpty() {
        let song = ProfileFixtures.maiSong(1, levels: ["13"])
        let best = [ProfileFixtures.maiBest(song, levelIndex: 0, achievements: 100.6, judgeStatus: "ap")]
        let custom = CFQNUser.Maimai.Custom(orig: best, recent: [], infos: [], list: [])
        #expect(custom.rankCounter == [1, 0, 0, 0, 0, 0, 0])
        #expect(custom.statusCounter == [0, 1, 0, 0, 0])
    }

    @Test func maimaiCustomExcludesUtageAndDeduplicatesBestToMatchLevelRecords() {
        let regular = ProfileFixtures.maiSong(1, levels: ["13", "14", "", "", ""])
        let utage = ProfileFixtures.maiSong(100_001, type: "UTAGE", genre: "宴会場", levels: ["13", "14?"])
        let best = [
            ProfileFixtures.maiBest(regular, levelIndex: 0, achievements: 100.6, judgeStatus: "app"),
            // Duplicate on same chart: must be ignored
            ProfileFixtures.maiBest(regular, levelIndex: 0, achievements: 98.0, judgeStatus: ""),
            // Utage chart entries: must not enter regular stats
            ProfileFixtures.maiBest(utage, levelIndex: 0, achievements: 100.8, judgeStatus: "ap"),
            ProfileFixtures.maiBest(utage, levelIndex: 1, achievements: 99.0, judgeStatus: "fc"),
        ]
        let custom = CFQNUser.Maimai.Custom(orig: best, recent: [], infos: [], list: [regular, utage])
        let levelTotal = custom.levelRecords.levels.map(\.count).reduce(0, +)
        let levelPlayed = custom.levelRecords.levels.map(\.playedCount).reduce(0, +)
        #expect(levelTotal == 2)
        #expect(custom.catalogChartCount == levelTotal)
        #expect(levelPlayed == 1)
        #expect(custom.rankCounter.reduce(0, +) == levelPlayed)
        #expect(custom.statusCounter.reduce(0, +) == levelPlayed)
        #expect(custom.rankCounter == [1, 0, 0, 0, 0, 0, 0])
        #expect(custom.statusCounter == [1, 0, 0, 0, 0])
    }

    @Test func chunithmCustomWorksWithoutNewRatingOrRecent() {
        let song = ProfileFixtures.chuSong(1, levels: ["4", "7", "10", "13", ""])
        let bestEntry = ProfileFixtures.chuBest(song, levelIndex: 3, score: 1_009_000, judgeStatus: "alljustice")
        let ratingEntry = UserChunithmRatingListEntry(
            index: 0, musicId: 1, score: 1_009_000, levelIndex: 3, associatedBestEntry: bestEntry
        )
        let custom = CFQNUser.Chunithm.Custom(
            rating: UserChunithmRatingList(best: [ratingEntry], new: [], candidate: []),
            recent: [],
            best: [bestEntry],
            list: [song],
            delta: []
        )
        #expect(custom.b30 > 0)
        #expect(custom.n20 == 0)
        #expect(custom.rankCounter == [1, 0, 0, 0, 0, 0, 0])
        #expect(custom.statusCounter == [0, 1, 0, 0, 0])
        #expect(custom.levelRecords.levels.count == 24)
        #expect(custom.levelRecords.levels.map(\.count).reduce(0, +) == 4)
    }

    @Test func chunithmCustomBuildsCatalogWithEmptyScoresAndFallsBackWithEmptyList() {
        let song = ProfileFixtures.chuSong(1, levels: ["", "", "10", "13", ""])
        let catalogOnly = CFQNUser.Chunithm.Custom(
            rating: .empty, recent: [], best: [], list: [song], delta: []
        )
        #expect(catalogOnly.levelRecords.levels.count == 24)
        #expect(catalogOnly.levelRecords.levels.map(\.count).reduce(0, +) == 2)
        #expect(catalogOnly.genreList == ["Genre"])
        #expect(catalogOnly.versionList == ["CHUNITHM"])
        #expect(catalogOnly.levelList == ["10", "13"])

        let bestOnly = CFQNUser.Chunithm.Custom(
            rating: .empty,
            recent: [],
            best: [ProfileFixtures.chuBest(song, levelIndex: 3, score: 900_000, clearStatus: "notclear")],
            list: [],
            delta: []
        )
        #expect(bestOnly.rankCounter == [0, 0, 0, 0, 0, 0, 1])
        #expect(bestOnly.statusCounter == [0, 0, 0, 0, 1])
    }

    @Test func chunithmPreparePreservesB30WhenNewRatingIsEmpty() {
        let song = ProfileFixtures.chuSong(1, levels: ["", "", "", "13", ""])
        var chu = CFQNUser.Chunithm()
        chu.best = [
            UserChunithmBestScoreEntry(
                musicId: 1, levelIndex: 3, score: 1_009_000, rankIndex: 12,
                clearStatus: "clear", judgeStatus: "alljustice", chainStatus: "",
                lastModified: 1_700_000_000, associatedSong: nil
            )
        ]
        chu.rating = UserChunithmRatingList(
            best: [UserChunithmRatingListEntry(index: 0, musicId: 1, score: 1_009_000, levelIndex: 3, associatedBestEntry: nil)],
            new: [],
            candidate: []
        )
        let (_, preparedChu) = CFQNUser.prepare(
            maimai: CFQNUser.Maimai(), chunithm: chu, songs: [], musics: [song], username: "tester"
        )
        #expect(preparedChu.rating.best.count == 1)
        #expect(preparedChu.custom.b30 > 0)
        #expect(preparedChu.custom.n20 == 0)
    }

    @Test func chunithmCustomReconcilesCountersWithRegularCharts() {
        var song = ProfileFixtures.chuSong(1, levels: ["", "7", "10", "13", ""], worldsEndEnabled: true)
        song.charts.advanced.enabled = false
        let best = [
            ProfileFixtures.chuBest(song, levelIndex: 2, score: 1_008_000, judgeStatus: "fullcombo"),
            // Duplicate best on levelIndex 2
            ProfileFixtures.chuBest(song, levelIndex: 2, score: 970_000, clearStatus: "notclear"),
            // Disabled chart
            ProfileFixtures.chuBest(song, levelIndex: 1, score: 1_009_000, judgeStatus: "alljustice"),
            // WORLD'S END chart
            ProfileFixtures.chuBest(song, levelIndex: 5, score: 1_010_000, judgeStatus: "alljustice"),
        ]
        let custom = CFQNUser.Chunithm.Custom(
            rating: .empty, recent: [], best: best, list: [song], delta: []
        )
        let levelTotal = custom.levelRecords.levels.map(\.count).reduce(0, +)
        let levelPlayed = custom.levelRecords.levels.map(\.playedCount).reduce(0, +)
        #expect(levelTotal == 2)
        #expect(custom.catalogChartCount == levelTotal)
        #expect(levelPlayed == 1)
        #expect(custom.rankCounter.reduce(0, +) == levelPlayed)
        #expect(custom.statusCounter.reduce(0, +) == levelPlayed)
        #expect(custom.rankCounter == [0, 1, 0, 0, 0, 0, 0])
        #expect(custom.statusCounter == [0, 0, 1, 0, 0])
    }

    @Test func validChartKeysAndFilteredBestAgreeAcrossBothGames() {
        let maiReg = ProfileFixtures.maiSong(1, levels: ["13", "", "", "14"])
        let maiUtage = ProfileFixtures.maiSong(100_001, type: "UTAGE", genre: "宴会場", levels: ["14?"])
        let maiKeys = CFQMaimaiLevelRecords.validChartKeys(from: [maiReg, maiUtage])
        #expect(maiKeys.count == 2)
        let maiFiltered = CFQMaimaiLevelRecords.filteredBest(
            [
                ProfileFixtures.maiBest(maiReg, levelIndex: 0, achievements: 100.5),
                ProfileFixtures.maiBest(maiReg, levelIndex: 0, achievements: 99.0),
                ProfileFixtures.maiBest(maiUtage, levelIndex: 0, achievements: 100.0),
            ],
            validChartKeys: maiKeys
        )
        #expect(maiFiltered.count == 1)

        var chuSong = ProfileFixtures.chuSong(2, levels: ["4", "7", "10", "", ""], worldsEndEnabled: true)
        chuSong.charts.advanced.enabled = false
        let chuKeys = CFQChunithmLevelRecords.validChartKeys(from: [chuSong])
        #expect(chuKeys.count == 2)
        let chuFiltered = CFQChunithmLevelRecords.filteredBest(
            [
                ProfileFixtures.chuBest(chuSong, levelIndex: 0, score: 1_009_000),
                ProfileFixtures.chuBest(chuSong, levelIndex: 0, score: 990_000),
                ProfileFixtures.chuBest(chuSong, levelIndex: 1, score: 1_008_000),
                ProfileFixtures.chuBest(chuSong, levelIndex: 5, score: 1_010_000),
            ],
            validChartKeys: chuKeys
        )
        #expect(chuFiltered.count == 1)
    }
}
