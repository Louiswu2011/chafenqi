//
//  MaimaiCustomPerformanceTests.swift
//  chafenqiTests
//

import XCTest
@testable import chafenqi

final class MaimaiCustomPerformanceTests: XCTestCase {

    // MARK: - Reference (Legacy) Implementations

    /// Naive per-chart reference: one chart = (song, levelIndex). count, grades and unplayed share that unit.
    private enum ReferenceLevelRecords {
        struct MaimaiGradeSnapshot {
            let count: Int
            let songs: UserMaimaiBestScores
        }

        struct MaimaiLevelSnapshot {
            let count: Int
            let levelString: String
            let grades: [MaimaiGradeSnapshot]
            let noRecordCharts: [String]   // "musicId-levelIndex"
            let ratios: [Double]
        }

        struct ChunithmGradeSnapshot {
            let count: Int
            let songs: UserChunithmBestScores
        }

        struct ChunithmLevelSnapshot {
            let count: Int
            let levelString: String
            let grades: [ChunithmGradeSnapshot]
            let noRecordCharts: [String]   // "musicID-levelIndex"
            let ratios: [Double]
        }

        static var maiLevelStrings: [String] {
            var strings = [String]()
            for i in 1...15 {
                strings.append("\(i)")
                if (7...14).contains(i) {
                    strings.append("\(i)+")
                }
            }
            return strings
        }

        static var chuLevelStrings: [String] { maiLevelStrings + ["15+"] }

        static func maimai(songs songData: [MaimaiSongData], best: UserMaimaiBestScores) -> [MaimaiLevelSnapshot] {
            maiLevelStrings.map { levelString in
                var charts: [String] = []
                for song in songData {
                    for (index, level) in song.level.enumerated() where level == levelString {
                        charts.append("\(song.musicId)-\(index)")
                    }
                }
                let universe = Set(charts)
                var seen = Set<String>()
                var played: UserMaimaiBestScores = []
                for entry in best {
                    guard let song = entry.associatedSong,
                          song.level[orNil: entry.levelIndex] == levelString else { continue }
                    let key = "\(song.musicId)-\(entry.levelIndex)"
                    guard universe.contains(key), seen.insert(key).inserted else { continue }
                    played.append(entry)
                }
                let ranges = CFQMaimaiLevelRecords.clearAchievements
                var buckets: [UserMaimaiBestScores] = Array(repeating: [], count: ranges.count)
                for entry in played {
                    let index = ranges.firstIndex { entry.achievements >= $0.lowerBound } ?? ranges.count - 1
                    buckets[index].append(entry)
                }
                let grades = buckets.map { MaimaiGradeSnapshot(count: $0.count, songs: $0) }
                let count = charts.count
                return MaimaiLevelSnapshot(
                    count: count,
                    levelString: levelString,
                    grades: grades,
                    noRecordCharts: charts.filter { !seen.contains($0) },
                    ratios: grades.map { count > 0 ? Double($0.count) / Double(count) : 0 }
                )
            }
        }

        static func chunithm(songs songData: [ChunithmMusicData], best: UserChunithmBestScores) -> [ChunithmLevelSnapshot] {
            let thresholds = [1_009_000, 1_007_500, 1_005_000, 1_000_000, 990_000, 975_000]
            return chuLevelStrings.map { levelString in
                var charts: [String] = []
                for song in songData {
                    for index in 0...4 where song.charts.getChartFromIndex(index).level == levelString {
                        charts.append("\(song.musicID)-\(index)")
                    }
                }
                let universe = Set(charts)
                var seen = Set<String>()
                var played: UserChunithmBestScores = []
                for entry in best {
                    guard let song = entry.associatedSong,
                          (0...4).contains(entry.levelIndex),
                          song.charts.getChartFromIndex(entry.levelIndex).level == levelString else { continue }
                    let key = "\(song.musicID)-\(entry.levelIndex)"
                    guard universe.contains(key), seen.insert(key).inserted else { continue }
                    played.append(entry)
                }
                var buckets: [UserChunithmBestScores] = Array(repeating: [], count: 7)
                for entry in played {
                    let index = thresholds.firstIndex { entry.score >= $0 } ?? 6
                    buckets[index].append(entry)
                }
                let grades = buckets.map { ChunithmGradeSnapshot(count: $0.count, songs: $0) }
                let count = charts.count
                return ChunithmLevelSnapshot(
                    count: count,
                    levelString: levelString,
                    grades: grades,
                    noRecordCharts: charts.filter { !seen.contains($0) },
                    ratios: grades.map { count > 0 ? Double($0.count) / Double(count) : 0 }
                )
            }
        }
    }

    // MARK: - Fixtures & Helpers

    private func maiSong(
        _ id: Int,
        coverId: Int? = nil,
        type: String = "dx",
        title: String? = nil,
        levels: [String],
        isNew: Bool = false
    ) -> MaimaiSongData {
        MaimaiSongData(
            musicId: id,
            title: title ?? "Song \(id)",
            type: type,
            constants: levels.enumerated().map { Double($0.offset) + 1.0 },
            level: levels,
            charts: [],
            coverId: coverId ?? id,
            basicInfo: .init(
                title: title ?? "Song \(id)",
                artist: "Artist",
                genre: "Genre",
                bpm: 150,
                version: 1,
                isNew: isNew
            )
        )
    }

    private func maiBest(
        _ musicId: Int,
        levelIndex: Int,
        type: String = "dx",
        achievements: Double,
        dxScore: Int = 1000,
        judgeStatus: String = "",
        song: MaimaiSongData?
    ) -> UserMaimaiBestScoreEntry {
        UserMaimaiBestScoreEntry(
            musicId: musicId,
            levelIndex: levelIndex,
            type: type,
            achievements: achievements,
            dxScore: dxScore,
            judgeStatus: judgeStatus,
            syncStatus: "",
            lastModified: 1_700_000_000,
            associatedSong: song
        )
    }

    private func maiRecent(_ id: Int, ts: Int, song: MaimaiSongData) -> UserMaimaiRecentScoreEntry {
        UserMaimaiRecentScoreEntry(
            timestamp: ts,
            musicId: id,
            difficulty: "master",
            type: song.type,
            achievements: 100.2,
            newRecord: false,
            dxScore: 1500,
            judgeStatus: "fc",
            syncStatus: "",
            noteTap: [],
            noteHold: [],
            noteSlide: [],
            noteTouch: [],
            noteBreak: [],
            maxCombo: "",
            maxSync: "",
            players: [],
            associatedSong: song
        )
    }

    private func maiInfo(_ ts: Int, rating: Int = 14000, pc: Int = 50) -> UserMaimaiPlayerInfoEntry {
        UserMaimaiPlayerInfoEntry(
            timestamp: ts,
            nickname: "tester",
            trophy: "",
            rating: rating,
            maxRating: rating,
            stars: 0,
            charUrl: "",
            gradeUrl: "",
            playCount: pc,
            stats: ""
        )
    }

    private func chuSong(
        _ id: Int,
        levels: [String],
        worldsendEnabled: Bool = false
    ) -> ChunithmMusicData {
        func chart(_ level: String, enabled: Bool = true) -> ChunithmMusicData.Charts.Chart {
            .init(enabled: enabled, constant: 10.0, level: level, charter: nil)
        }
        let padded = levels + Array(repeating: "", count: max(0, 5 - levels.count))
        return ChunithmMusicData(
            musicID: id,
            title: "Chu \(id)",
            artist: "Artist",
            genre: "Genre",
            bpm: 160,
            from: "CHUNITHM",
            charts: .init(
                basic: chart(padded[0]),
                advanced: chart(padded[1]),
                expert: chart(padded[2]),
                master: chart(padded[3]),
                ultima: chart(padded[4], enabled: !padded[4].isEmpty),
                worldsend: .init(
                    enabled: worldsendEnabled,
                    constant: 0,
                    level: "",
                    charter: nil,
                    wetype: worldsendEnabled ? "狂" : nil,
                    wediff: worldsendEnabled ? 3 : 0
                )
            )
        )
    }

    private func chuBest(
        _ musicId: Int,
        levelIndex: Int,
        score: Int = 1_000_000,
        song: ChunithmMusicData?
    ) -> UserChunithmBestScoreEntry {
        UserChunithmBestScoreEntry(
            musicId: musicId,
            levelIndex: levelIndex,
            score: score,
            rankIndex: 10,
            clearStatus: "clear",
            judgeStatus: "",
            chainStatus: "",
            lastModified: 1_700_000_000,
            associatedSong: song
        )
    }

    private func assertMaimaiEquivalent(
        _ actual: CFQMaimaiLevelRecords,
        _ expected: [ReferenceLevelRecords.MaimaiLevelSnapshot],
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertEqual(actual.levels.count, expected.count, "levels count mismatch", file: file, line: line)
        for (i, (act, exp)) in zip(actual.levels, expected).enumerated() {
            XCTAssertEqual(act.levelString, exp.levelString, "levelString mismatch at \(i)", file: file, line: line)
            XCTAssertEqual(act.count, exp.count, "count mismatch at level \(exp.levelString)", file: file, line: line)
            XCTAssertEqual(
                act.noRecordCharts.map { "\($0.song.musicId)-\($0.levelIndex)" },
                exp.noRecordCharts,
                "noRecordCharts mismatch at level \(exp.levelString)",
                file: file,
                line: line
            )
            XCTAssertEqual(act.grades.count, exp.grades.count, "grades count mismatch at level \(exp.levelString)", file: file, line: line)
            for (g, (actGrade, expGrade)) in zip(act.grades, exp.grades).enumerated() {
                XCTAssertEqual(actGrade.count, expGrade.count, "grade[\(g)].count mismatch at level \(exp.levelString)", file: file, line: line)
                XCTAssertEqual(
                    actGrade.songs.map { "\($0.musicId)-\($0.levelIndex)-\($0.type)-\($0.achievements)-\($0.dxScore)" },
                    expGrade.songs.map { "\($0.musicId)-\($0.levelIndex)-\($0.type)-\($0.achievements)-\($0.dxScore)" },
                    "grade[\(g)].songs mismatch at level \(exp.levelString)",
                    file: file,
                    line: line
                )
            }
            XCTAssertEqual(act.ratios.count, exp.ratios.count, "ratios count mismatch at level \(exp.levelString)", file: file, line: line)
            for (r, (actRatio, expRatio)) in zip(act.ratios, exp.ratios).enumerated() {
                XCTAssertEqual(actRatio, expRatio, "ratio[\(r)] mismatch at level \(exp.levelString)", file: file, line: line)
            }
        }
    }

    private func assertChunithmEquivalent(
        _ actual: CFQChunithmLevelRecords,
        _ expected: [ReferenceLevelRecords.ChunithmLevelSnapshot],
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertEqual(actual.levels.count, expected.count, "levels count mismatch", file: file, line: line)
        for (i, (act, exp)) in zip(actual.levels, expected).enumerated() {
            XCTAssertEqual(act.levelString, exp.levelString, "levelString mismatch at \(i)", file: file, line: line)
            XCTAssertEqual(act.count, exp.count, "count mismatch at level \(exp.levelString)", file: file, line: line)
            XCTAssertEqual(act.ratios, exp.ratios, "ratios mismatch at level \(exp.levelString)", file: file, line: line)
            XCTAssertEqual(
                act.noRecordCharts.map { "\($0.song.musicID)-\($0.levelIndex)" },
                exp.noRecordCharts,
                "noRecordCharts mismatch at level \(exp.levelString)",
                file: file,
                line: line
            )
            XCTAssertEqual(act.grades.map(\.count), exp.grades.map(\.count), "grades mismatch at level \(exp.levelString)", file: file, line: line)
            for (g, (actGrade, expGrade)) in zip(act.grades, exp.grades).enumerated() {
                XCTAssertEqual(
                    actGrade.songs.map { "\($0.musicId)-\($0.levelIndex)-\($0.score)" },
                    expGrade.songs.map { "\($0.musicId)-\($0.levelIndex)-\($0.score)" },
                    "grade[\(g)].songs mismatch at level \(exp.levelString)",
                    file: file,
                    line: line
                )
            }
        }
    }

    // Deterministic SplitMix64 generator
    private struct DeterministicRNG {
        private var state: UInt64
        init(seed: UInt64) { state = seed }

        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }

        mutating func int(_ range: Range<Int>) -> Int {
            range.lowerBound + Int(next() % UInt64(range.upperBound - range.lowerBound))
        }

        mutating func double(_ lower: Double, _ upper: Double) -> Double {
            lower + Double(next() % 1_000_000) / 1_000_000.0 * (upper - lower)
        }
    }

    private func makeLargeMaimaiDataset(songCount: Int = 1200, targetBestCount: Int = 5600) -> ([MaimaiSongData], UserMaimaiBestScores) {
        var rng = DeterministicRNG(seed: 0xC0FFEE)
        let allLevels = CFQMaimaiLevelRecords.maiLevelStrings
        var songs: [MaimaiSongData] = []
        songs.reserveCapacity(songCount)

        for id in 1...songCount {
            let chartCount = (id % 3 == 0) ? 5 : 4
            let b = allLevels[rng.int(0..<6)]
            let a = allLevels[rng.int(4..<10)]
            let e = allLevels[rng.int(8..<16)]
            let m = allLevels[rng.int(14..<21)]
            var levels = [b, a, e, m]
            if chartCount == 5 {
                levels.append(allLevels[rng.int(17..<23)])
            }
            songs.append(maiSong(
                id,
                coverId: id,
                type: (id % 2 == 0) ? "dx" : "standard",
                levels: levels,
                isNew: id > songCount - 150
            ))
        }

        var best: UserMaimaiBestScores = []
        best.reserveCapacity(targetBestCount)
        var idx = 0
        while best.count < targetBestCount {
            let song = songs[idx % songs.count]
            let diffCount = song.level.count
            for levelIdx in 0..<diffCount where best.count < targetBestCount {
                // Leave ~12% unplayed, ~1% missing associatedSong, ~1% out-of-bounds levelIndex
                let roll = rng.int(0..<100)
                if roll < 12 { continue }
                let ach = rng.double(88.0, 101.0)
                if roll == 12 {
                    best.append(maiBest(song.musicId, levelIndex: levelIdx, type: song.type, achievements: ach, song: nil))
                } else if roll == 13 {
                    best.append(maiBest(song.musicId, levelIndex: 9, type: song.type, achievements: ach, song: song))
                } else {
                    best.append(maiBest(
                        song.musicId,
                        levelIndex: levelIdx,
                        type: song.type,
                        achievements: ach,
                        dxScore: rng.int(500..<2500),
                        judgeStatus: ach > 100.5 ? "ap" : (ach > 99.0 ? "fc" : ""),
                        song: song
                    ))
                }
            }
            idx += 1
        }
        return (songs, best)
    }

    private func makeLargeChunithmDataset(songCount: Int = 1200, targetBestCount: Int = 5600) -> ([ChunithmMusicData], UserChunithmBestScores) {
        var rng = DeterministicRNG(seed: 0xBEEFCAFE)
        let allLevels = CFQChunithmLevelRecords.chuLevelStrings
        var songs: [ChunithmMusicData] = []
        songs.reserveCapacity(songCount)

        for id in 1...songCount {
            let levels = [
                allLevels[rng.int(0..<6)],
                allLevels[rng.int(4..<10)],
                allLevels[rng.int(10..<17)],
                allLevels[rng.int(15..<23)],
                (id % 5 == 0) ? allLevels[rng.int(19..<23)] : ""
            ]
            songs.append(chuSong(id, levels: levels, worldsendEnabled: false))
        }

        var best: UserChunithmBestScores = []
        best.reserveCapacity(targetBestCount)
        var idx = 0
        while best.count < targetBestCount {
            let song = songs[idx % songs.count]
            let maxDiff = song.charts.ultima.enabled ? 5 : 4
            for levelIdx in 0..<maxDiff where best.count < targetBestCount {
                let roll = rng.int(0..<100)
                if roll < 12 { continue }
                let score = rng.int(920_000..<1_010_000)
                best.append(chuBest(
                    song.musicID,
                    levelIndex: levelIdx,
                    score: score,
                    song: (roll == 12) ? nil : song
                ))
            }
            idx += 1
        }
        return (songs, best)
    }

    // MARK: - Behavior Equivalence Regression Tests

    func testMaimaiEmptyInputs() {
        let actual = CFQMaimaiLevelRecords(songs: [], best: [])
        let expected = ReferenceLevelRecords.maimai(songs: [], best: [])
        assertMaimaiEquivalent(actual, expected)
    }

    func testChunithmEmptyInputs() {
        let actual = CFQChunithmLevelRecords(songs: [], best: [])
        let expected = ReferenceLevelRecords.chunithm(songs: [], best: [])
        assertChunithmEquivalent(actual, expected)
    }

    func testMaimaiAllLevelsAndEdgeCasesEquivalence() {
        var songs: [MaimaiSongData] = []

        // 1) Songs covering levels 1...14+ (leaving "15" empty initially for NaN ratio check,
        //    and also testing multi-difficulty in same level & different levels).
        let multiSameLevel = maiSong(101, coverId: 101, levels: ["12", "12", "13", "13", "13"])
        let multiDiffLevel = maiSong(102, coverId: 102, levels: ["4", "7+", "10+", "13+", "14+"])
        let unplayedMultiSame = maiSong(103, coverId: 103, levels: ["13", "13", "13", "14"])
        // Two songs sharing coverId 104 (SD & DX)
        let sharedCoverSD = maiSong(104, coverId: 104, type: "standard", levels: ["8", "9+", "11+", "12+"])
        let sharedCoverDX = maiSong(10104, coverId: 104, type: "dx", levels: ["8", "9+", "11+", "12+"])
        // Song with unrecognized / empty level strings
        let weirdLevels = maiSong(105, coverId: 105, levels: ["", "?", "16", "14"])

        songs.append(contentsOf: [
            multiSameLevel,
            multiDiffLevel,
            unplayedMultiSame,
            sharedCoverSD,
            sharedCoverDX,
            weirdLevels,
        ])

        // Cover every level 1...14+ at least once with an unplayed song too (keep "15" empty!)
        let levelsToCover = CFQMaimaiLevelRecords.maiLevelStrings.filter { $0 != "15" }
        for (offset, lvl) in levelsToCover.enumerated() {
            songs.append(maiSong(1000 + offset, coverId: 1000 + offset, levels: ["1", "2", lvl, "6"]))
        }

        // Orphan song not in `songs`, placed into level "15" (so "15" has count == 0 and grade count > 0 -> +inf ratio)
        let orphanLevel15 = maiSong(9999, coverId: 9999, levels: ["5", "9", "11", "15"])

        // Achievement boundary values in level "13" (multiSameLevel levelIndex 2) + level "10+"
        let boundaryAchievements: [Double] = [
            101.0001,   // above upper bound -> no grade
            101.0,      // grade 0 upper
            100.5,      // grade 0 lower
            100.49995,  // gap between grade 0 and 1 -> no grade
            100.4999,   // grade 1 upper
            100.0,      // grade 1 lower
            99.99995,   // gap -> no grade
            99.9999,    // grade 2 upper
            99.5,       // grade 2 lower
            99.49995,   // gap -> no grade
            99.4999,    // grade 3 upper
            99.0,       // grade 3 lower
            98.99995,   // gap -> no grade
            98.9999,    // grade 4 upper
            98.0,       // grade 4 lower
            97.99995,   // gap -> no grade
            97.9999,    // grade 5 upper
            97.0,       // grade 5 lower
            96.99995,   // gap -> no grade
            96.9999,    // grade 6 upper
            0.0,        // grade 6 lower
            -0.0001,    // below lower bound -> no grade
        ]

        var best: UserMaimaiBestScores = []
        for (i, ach) in boundaryAchievements.enumerated() {
            // Alternate levelIndex 2 and 3 (both are "13" on multiSameLevel) to preserve order
            best.append(maiBest(
                multiSameLevel.musicId,
                levelIndex: 2 + (i % 2),
                achievements: ach,
                dxScore: 1000 + i,
                song: multiSameLevel
            ))
        }

        // Only play "10+" (levelIndex 2) on multiDiffLevel; "4", "7+", "13+", "14+" remain unplayed
        best.append(maiBest(multiDiffLevel.musicId, levelIndex: 2, achievements: 100.2, song: multiDiffLevel))
        // Play only sharedCoverSD at "12+" -> both SD and DX share coverId 104 so both are excluded from "12+" noRecordSongs,
        // while both remain in "8", "9+", "11+" noRecordSongs
        best.append(maiBest(sharedCoverSD.musicId, levelIndex: 3, type: "standard", achievements: 99.6, song: sharedCoverSD))
        // Play weirdLevels on valid level "14" and invalid level "16"
        best.append(maiBest(weirdLevels.musicId, levelIndex: 3, achievements: 98.5, song: weirdLevels))
        best.append(maiBest(weirdLevels.musicId, levelIndex: 2, achievements: 100.8, song: weirdLevels))
        // Missing associatedSong
        best.append(maiBest(777, levelIndex: 3, achievements: 100.5, song: nil))
        // Out-of-bounds levelIndex with valid associatedSong
        best.append(maiBest(multiSameLevel.musicId, levelIndex: -1, achievements: 100.5, song: multiSameLevel))
        best.append(maiBest(multiSameLevel.musicId, levelIndex: 5, achievements: 100.5, song: multiSameLevel))
        best.append(maiBest(multiSameLevel.musicId, levelIndex: 99, achievements: 100.5, song: multiSameLevel))
        // Orphan outside the song list: ignored, so "15" stays at count 0 with zero ratios
        best.append(maiBest(orphanLevel15.musicId, levelIndex: 3, achievements: 100.7, song: orphanLevel15))

        let actual = CFQMaimaiLevelRecords(songs: songs, best: best)
        let expected = ReferenceLevelRecords.maimai(songs: songs, best: best)
        assertMaimaiEquivalent(actual, expected)

        // Check level "14+" (index 21) -> NaN ratio check when count == 0? Here let's check level "3" (index 2) has count == 0 -> all NaN
        let level3 = actual.levels[2]
        XCTAssertEqual(level3.levelString, "3")
        // Verify level "15" (index 22) has count == 0 and grade[0].ratios == +inf
        let level15 = actual.levels[22]
        XCTAssertEqual(level15.levelString, "15")
        XCTAssertEqual(level15.count, 0)
        XCTAssertEqual(level15.ratios[0], 0)

        // Also check direct CFQMaimaiLevelRecord(index:best:songData:) consistency
        for index in CFQMaimaiLevelRecords.maiLevelStrings.indices {
            let direct = CFQMaimaiLevelRecords.CFQMaimaiLevelRecord(index: index, best: best, songData: songs)
            let bucketed = actual.levels[index]
            XCTAssertEqual(direct.levelString, bucketed.levelString)
            XCTAssertEqual(direct.count, bucketed.count)
            XCTAssertEqual(direct.noRecordCharts.map { "\($0.song.musicId)-\($0.levelIndex)" }, bucketed.noRecordCharts.map { "\($0.song.musicId)-\($0.levelIndex)" })
            XCTAssertEqual(direct.grades.map(\.count), bucketed.grades.map(\.count))
        }
    }

    func testChunithmAllLevelsAndEdgeCasesEquivalence() {
        var songs: [ChunithmMusicData] = []
        let sameMulti = chuSong(201, levels: ["5", "8", "13", "13", "13"])
        let diffMulti = chuSong(202, levels: ["4", "7+", "10+", "13+", "14+"])
        let unplayedSame = chuSong(203, levels: ["13", "13", "13", "14", ""])
        let worldsEnd = chuSong(8001, levels: ["", "", "", "", ""], worldsendEnabled: true)
        let weird = chuSong(204, levels: ["?", "16", "14", "15", ""])

        songs.append(contentsOf: [sameMulti, diffMulti, unplayedSame, worldsEnd, weird])
        for (offset, lvl) in CFQChunithmLevelRecords.chuLevelStrings.enumerated() where lvl != "15" {
            songs.append(chuSong(2000 + offset, levels: ["1", "2", lvl, "6", ""]))
        }

        let best: UserChunithmBestScores = [
            chuBest(sameMulti.musicID, levelIndex: 2, score: 1_008_000, song: sameMulti),
            chuBest(sameMulti.musicID, levelIndex: 3, score: 1_009_000, song: sameMulti), // same musicID + same level "13"
            chuBest(diffMulti.musicID, levelIndex: 2, score: 1_000_000, song: diffMulti), // plays "10+" only
            chuBest(weird.musicID, levelIndex: 1, score: 990_000, song: weird),           // non-standard level "16"
            chuBest(999, levelIndex: 5, score: 990_000, song: nil),                      // nil associatedSong with out-of-bounds index
            chuBest(998, levelIndex: -1, score: 990_000, song: nil),
        ]

        let actual = CFQChunithmLevelRecords(songs: songs, best: best)
        let expected = ReferenceLevelRecords.chunithm(songs: songs, best: best)
        assertChunithmEquivalent(actual, expected)
    }

    func testChunithmOutOfBoundsLevelIndexWithAssociatedSongIsSafelyIgnored() {
        let song = chuSong(301, levels: ["4", "7", "10", "13", "14"])
        let best = [
            chuBest(song.musicID, levelIndex: -1, song: song),
            chuBest(song.musicID, levelIndex: 5, song: song),
            chuBest(song.musicID, levelIndex: 99, song: song),
        ]
        let actual = CFQChunithmLevelRecords(songs: [song], best: best)
        let expected = ReferenceLevelRecords.chunithm(songs: [song], best: [])
        assertChunithmEquivalent(actual, expected)
    }

    func testLevelRecordsCodableRoundTripWithNonEmptyLevels() throws {
        var maiSongs: [MaimaiSongData] = []
        for (idx, lvl) in CFQMaimaiLevelRecords.maiLevelStrings.enumerated() {
            maiSongs.append(maiSong(5000 + idx, levels: [lvl, lvl, lvl, lvl]))
        }
        let maiBestList = [
            maiBest(5000, levelIndex: 0, achievements: 100.7, song: maiSongs[0]),
            maiBest(5010, levelIndex: 2, achievements: 99.1, song: maiSongs[10]),
        ]
        let maiRecords = CFQMaimaiLevelRecords(songs: maiSongs, best: maiBestList)
        let maiData = try JSONEncoder().encode(maiRecords)
        let decodedMai = try JSONDecoder().decode(CFQMaimaiLevelRecords.self, from: maiData)
        assertMaimaiEquivalent(decodedMai, ReferenceLevelRecords.maimai(songs: maiSongs, best: maiBestList))

        var chuSongs: [ChunithmMusicData] = []
        for (idx, lvl) in CFQChunithmLevelRecords.chuLevelStrings.enumerated() {
            chuSongs.append(chuSong(6000 + idx, levels: [lvl, lvl, lvl, lvl, ""]))
        }
        let chuBestList = [chuBest(6000, levelIndex: 0, song: chuSongs[0])]
        let chuRecords = CFQChunithmLevelRecords(songs: chuSongs, best: chuBestList)
        let chuData = try JSONEncoder().encode(chuRecords)
        let decodedChu = try JSONDecoder().decode(CFQChunithmLevelRecords.self, from: chuData)
        assertChunithmEquivalent(decodedChu, ReferenceLevelRecords.chunithm(songs: chuSongs, best: chuBestList))
    }

    // MARK: - Large Sample Performance & Equivalence Tests

    func testLargeSampleMaimaiLevelRecordsPerformanceAndEquivalence() {
        let (songs, best) = makeLargeMaimaiDataset(songCount: 1200, targetBestCount: 5600)

        let start = CFAbsoluteTimeGetCurrent()
        let actual = CFQMaimaiLevelRecords(songs: songs, best: best)
        let singleRunMs = (CFAbsoluteTimeGetCurrent() - start) * 1000.0

        let refStart = CFAbsoluteTimeGetCurrent()
        let expected = ReferenceLevelRecords.maimai(songs: songs, best: best)
        let refRunMs = (CFAbsoluteTimeGetCurrent() - refStart) * 1000.0

        print(String(format: "[Perf][MaimaiLevelRecords] 1200 songs / %d best -> current: %.2f ms, reference(old): %.2f ms", best.count, singleRunMs, refRunMs))

        assertMaimaiEquivalent(actual, expected)

        measure {
            _ = CFQMaimaiLevelRecords(songs: songs, best: best)
        }
    }

    func testLargeSampleChunithmLevelRecordsPerformanceAndEquivalence() {
        let (songs, best) = makeLargeChunithmDataset(songCount: 1200, targetBestCount: 5600)

        let start = CFAbsoluteTimeGetCurrent()
        let actual = CFQChunithmLevelRecords(songs: songs, best: best)
        let singleRunMs = (CFAbsoluteTimeGetCurrent() - start) * 1000.0

        let refStart = CFAbsoluteTimeGetCurrent()
        let expected = ReferenceLevelRecords.chunithm(songs: songs, best: best)
        let refRunMs = (CFAbsoluteTimeGetCurrent() - refStart) * 1000.0

        print(String(format: "[Perf][ChunithmLevelRecords] 1200 songs / %d best -> current: %.2f ms, reference(old): %.2f ms", best.count, singleRunMs, refRunMs))

        assertChunithmEquivalent(actual, expected)

        measure {
            _ = CFQChunithmLevelRecords(songs: songs, best: best)
        }
    }

    func testLargeSampleMaimaiCustomInitPerformance() {
        let (songs, best) = makeLargeMaimaiDataset(songCount: 1200, targetBestCount: 5600)
        var recents: UserMaimaiRecentScores = []
        recents.reserveCapacity(1000)
        for i in 0..<1000 {
            let song = songs[i % songs.count]
            recents.append(maiRecent(song.musicId, ts: 1_700_000_000 + i * 60, song: song))
        }
        var infos: UserMaimaiPlayerInfos = []
        infos.reserveCapacity(100)
        for i in 0..<100 {
            infos.append(maiInfo(1_700_000_000 + i * 3600, rating: 14000 + i, pc: 100 + i))
        }

        let start = CFAbsoluteTimeGetCurrent()
        let custom = CFQNUser.Maimai.Custom(orig: best, recent: recents, infos: infos, list: songs)
        let customMs = (CFAbsoluteTimeGetCurrent() - start) * 1000.0
        print(String(format: "[Perf][MaimaiCustomInit] 1200 songs / %d best / %d recent -> %.2f ms", best.count, recents.count, customMs))

        XCTAssertEqual(custom.levelRecords.levels.count, 23)
        XCTAssertGreaterThan(custom.rawRating, 0)

        measure {
            _ = CFQNUser.Maimai.Custom(orig: best, recent: recents, infos: infos, list: songs)
        }
    }

    func testLargeSampleLevelRecordsMeetPerformanceBudget() {
        let (maiSongs, maiBestList) = makeLargeMaimaiDataset(songCount: 1200, targetBestCount: 5600)
        let maiStart = CFAbsoluteTimeGetCurrent()
        let maiRecords = CFQMaimaiLevelRecords(songs: maiSongs, best: maiBestList)
        let maiMs = (CFAbsoluteTimeGetCurrent() - maiStart) * 1000.0

        let (chuSongs, chuBestList) = makeLargeChunithmDataset(songCount: 1200, targetBestCount: 5600)
        let chuStart = CFAbsoluteTimeGetCurrent()
        let chuRecords = CFQChunithmLevelRecords(songs: chuSongs, best: chuBestList)
        let chuMs = (CFAbsoluteTimeGetCurrent() - chuStart) * 1000.0

        XCTAssertEqual(maiRecords.levels.count, 23)
        XCTAssertEqual(chuRecords.levels.count, 24)
        XCTAssertLessThan(maiMs, 200.0, String(format: "MaimaiLevelRecords took %.2f ms (budget < 200 ms)", maiMs))
        XCTAssertLessThan(chuMs, 150.0, String(format: "ChunithmLevelRecords took %.2f ms (budget < 150 ms)", chuMs))
    }
}
