//
//  CFQAuxData.swift
//  chafenqi
//
//  Created by xinyue on 2023/6/5.
//

import Foundation

struct CFQMaimaiDayRecords: Codable {
    struct CFQMaimaiDayRecord: Codable {
        var date: Date = Date()
        
        var ratingDelta = 0
        var pcDelta = 0
        var dxScoreDelta = 0
        var achievementDelta: Double = 0
        var syncPointDelta = 0
        
        var latestDelta: UserMaimaiPlayerInfoEntry?
        var recentEntries: UserMaimaiRecentScores = []
        
        var hasDelta = false
        
        init() {}
    }
    
    init() {}
    
    var dayPlayed = -1
    var records: [CFQMaimaiDayRecord] = []
    
    init(recents: UserMaimaiRecentScores, deltas: UserMaimaiPlayerInfos, calendar: Calendar = .current) {
        let playsByDay = DayBuckets.group(recents, calendar: calendar) { $0.timestamp }
        let lastDeltaByDay = DayBuckets.lastPerDay(deltas, calendar: calendar) { $0.timestamp }
        
        for (day, plays) in playsByDay.sorted(by: { $0.key < $1.key }) {
            var record = CFQMaimaiDayRecord()
            record.date = day
            record.recentEntries = plays
            
            if let last = lastDeltaByDay[day] {
                record.latestDelta = last
                
                if let secondLast = self.records.last?.latestDelta {
                    record.hasDelta = true
                    
                    record.ratingDelta = last.rating - secondLast.rating
                    record.pcDelta = last.playCount - secondLast.playCount
                    // TODO: At lease get total achievements back
                }
            }
            self.records.append(record)
        }
        
        dayPlayed = self.records.count
    }
}

struct CFQChunithmDayRecords: Codable {
    
    struct CFQChunithmDayRecord: Codable {
        var date: Date = Date()
        
        var ratingDelta: Double = 0
        var pcDelta: Int = 0
        var overpowerDelta: Double = 0
        var totalGoldDelta: Int = 0
        
        var latestDelta: UserChunithmPlayerInfo?
        var recentEntries: UserChunithmRecentScores = []
        
        var hasDelta = false
        
        init() {}
    }
    
    var dayPlayed = 0
    var records: [CFQChunithmDayRecord] = []
    
    init() {}
    
    init(recents: UserChunithmRecentScores, deltas: UserChunithmPlayerInfos, calendar: Calendar = .current) {
        let playsByDay = DayBuckets.group(recents, calendar: calendar) { $0.timestamp }
        let lastDeltaByDay = DayBuckets.lastPerDay(deltas, calendar: calendar) { $0.timestamp }
        
        for (day, plays) in playsByDay.sorted(by: { $0.key < $1.key }) {
            var record = CFQChunithmDayRecord()
            record.date = day
            record.recentEntries = plays
            
            if let last = lastDeltaByDay[day] {
                record.latestDelta = last
                
                if let secondLast = self.records.last?.latestDelta {
                    record.hasDelta = true
                    
                    record.ratingDelta = last.rating - secondLast.rating
                    record.pcDelta = last.playCount - secondLast.playCount
                    record.overpowerDelta = last.rawOverpower - secondLast.rawOverpower
                    record.totalGoldDelta = last.totalGold - secondLast.totalGold
                }
            }
            
            self.records.append(record)
        }
        
        dayPlayed = self.records.count
    }
}

/// Buckets timestamped items by the calendar day (start of day) they fall in.
private enum DayBuckets {
    static func group<T>(_ items: [T], calendar: Calendar, timestamp: (T) -> Int) -> [Date: [T]] {
        var result: [Date: [T]] = [:]
        for item in items {
            let day = calendar.startOfDay(for: Date(timeIntervalSince1970: TimeInterval(timestamp(item))))
            result[day, default: []].append(item)
        }
        return result
    }
    
    /// The last item (in array order) of each day.
    static func lastPerDay<T>(_ items: [T], calendar: Calendar, timestamp: (T) -> Int) -> [Date: T] {
        var result: [Date: T] = [:]
        for item in items {
            let day = calendar.startOfDay(for: Date(timeIntervalSince1970: TimeInterval(timestamp(item))))
            result[day] = item
        }
        return result
    }
}

private enum LevelStrings {
    /// `1`...`15` with a `+` step for 7...14 (maimai: 23 entries).
    static let all: [String] = make(includesFifteenPlus: false)

    /// Chunithm table: the maimai table plus `15+` (24 entries).
    static let chunithm: [String] = make(includesFifteenPlus: true)

    private static func make(includesFifteenPlus: Bool) -> [String] {
        var strings = [String]()
        strings.reserveCapacity(24)
        for i in 1...15 {
            strings.append("\(i)")
            if (7...14).contains(i) {
                strings.append("\(i)+")
            }
        }
        if includesFifteenPlus {
            strings.append("15+")
        }
        return strings
    }

    static let indexByString: [String: Int] = indexMap(all)
    static let chunithmIndexByString: [String: Int] = indexMap(chunithm)

    private static func indexMap(_ strings: [String]) -> [String: Int] {
        Dictionary(uniqueKeysWithValues: strings.enumerated().map { ($1, $0) })
    }
}

/// An unplayed (or played) chart: a song plus the difficulty index inside it.
struct CFQMaimaiChartRef: Codable, Hashable {
    var song: MaimaiSongData
    var levelIndex: Int
}

struct CFQChunithmChartRef: Codable, Hashable {
    var song: ChunithmMusicData
    var levelIndex: Int
}

/// Identifies one chart of one song.
struct CFQChartKey: Hashable {
    let musicId: Int
    let levelIndex: Int
}

/// Level completion is counted per chart: two charts of one song on the same level both count.
/// `count`, `grades` and the unplayed list always use that same unit, so
/// `sum(grades.count) + noRecordCharts.count == count`.
struct CFQMaimaiLevelRecords: Codable {
    static let clearAchievements = [100.5...101.00, 100.0...100.4999, 99.5...99.9999, 99.0...99.4999, 98.0...98.9999, 97.0...97.9999, 0.0...96.9999]
    static let maiLevelStrings: [String] = LevelStrings.all
    private static let gradeThresholds = [100.5, 100.0, 99.5, 99.0, 98.0, 97.0]

    /// Index into `clearAchievements`; values between ranges (or out of range) fall into the nearest lower bucket.
    static func gradeIndex(achievements: Double) -> Int {
        gradeThresholds.firstIndex { achievements >= $0 } ?? gradeThresholds.count
    }

    struct CFQMaimaiLevelRecord: Codable {
        struct CFQMaimaiGradeRecord: Codable {
            var count: Int = 0
            var songs: UserMaimaiBestScores = []

            init(range: ClosedRange<Double>, best: UserMaimaiBestScores) {
                songs = best.filter {
                    range.contains($0.achievements)
                }
                count = songs.count
            }

            init(songs: UserMaimaiBestScores) {
                self.songs = songs
                self.count = songs.count
            }
        }

        var count: Int = 0
        var levelString: String = ""
        var grades: [CFQMaimaiGradeRecord] = []
        var noRecordCharts: [CFQMaimaiChartRef] = []
        var ratios: [Double] = []

        var playedCount: Int { grades.reduce(0) { $0 + $1.count } }
        var unplayedRatio: Double { count > 0 ? Double(noRecordCharts.count) / Double(count) : 0 }

        private enum CodingKeys: String, CodingKey {
            case count, levelString, grades, noRecordCharts, ratios
        }

        /// Lenient on purpose: caches written by older builds lack `noRecordCharts`.
        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            count = try container.decodeIfPresent(Int.self, forKey: .count) ?? 0
            levelString = try container.decodeIfPresent(String.self, forKey: .levelString) ?? ""
            grades = try container.decodeIfPresent([CFQMaimaiGradeRecord].self, forKey: .grades) ?? []
            noRecordCharts = try container.decodeIfPresent([CFQMaimaiChartRef].self, forKey: .noRecordCharts) ?? []
            ratios = try container.decodeIfPresent([Double].self, forKey: .ratios) ?? []
        }

        init(index: Int, best: UserMaimaiBestScores, songData: [MaimaiSongData]) {
            let levelString = CFQMaimaiLevelRecords.maiLevelStrings[index]
            var charts: [CFQMaimaiChartRef] = []
            for song in songData where CFQMaimaiLevelRecords.isRegularSong(song) {
                for (levelIndex, level) in song.level.enumerated() where level == levelString {
                    charts.append(CFQMaimaiChartRef(song: song, levelIndex: levelIndex))
                }
            }
            let levelBest = best.filter { entry in
                guard let song = entry.associatedSong,
                      CFQMaimaiLevelRecords.isRegularSong(song) else { return false }
                return song.level[orNil: entry.levelIndex] == levelString
            }
            self.init(levelString: levelString, charts: charts, levelBest: levelBest)
        }

        /// `charts` is every chart on this level; `levelBest` the user's best entries (any level, extra ones are ignored).
        init(levelString: String, charts: [CFQMaimaiChartRef], levelBest: UserMaimaiBestScores) {
            self.levelString = levelString
            self.count = charts.count

            let universe = Set(charts.map { CFQChartKey(musicId: $0.song.musicId, levelIndex: $0.levelIndex) })
            var played = Set<CFQChartKey>()
            var gradeBuckets: [UserMaimaiBestScores] = Array(repeating: [], count: CFQMaimaiLevelRecords.clearAchievements.count)
            for entry in levelBest {
                guard let song = entry.associatedSong else { continue }
                let key = CFQChartKey(musicId: song.musicId, levelIndex: entry.levelIndex)
                guard universe.contains(key), played.insert(key).inserted else { continue }
                gradeBuckets[CFQMaimaiLevelRecords.gradeIndex(achievements: entry.achievements)].append(entry)
            }
            self.noRecordCharts = charts.filter {
                !played.contains(CFQChartKey(musicId: $0.song.musicId, levelIndex: $0.levelIndex))
            }
            self.grades = gradeBuckets.map { CFQMaimaiGradeRecord(songs: $0) }
            self.ratios = self.grades.map { count > 0 ? Double($0.count) / Double(count) : 0 }
        }
    }

    var levels: [CFQMaimaiLevelRecord] = []

    /// Excludes utage songs (`宴会場` / `UTAGE`).
    static func isRegularSong(_ song: MaimaiSongData) -> Bool {
        song.basicInfo.genre != "宴会場" && song.type.uppercased() != "UTAGE"
    }

    /// Valid regular chart keys in the 23-level table (excluding empty levels, utage, and non-standard levels).
    static func validChartKeys(from songs: [MaimaiSongData]) -> Set<CFQChartKey> {
        var keys = Set<CFQChartKey>()
        keys.reserveCapacity(songs.count * 5)
        let levelIndexMap = LevelStrings.indexByString
        for song in songs where isRegularSong(song) {
            for (levelIndex, level) in song.level.enumerated() where levelIndexMap[level] != nil {
                keys.insert(CFQChartKey(musicId: song.musicId, levelIndex: levelIndex))
            }
        }
        return keys
    }

    /// Deduplicates `best` by chart key and keeps only entries matching `validChartKeys`.
    static func filteredBest(_ best: UserMaimaiBestScores, validChartKeys: Set<CFQChartKey>) -> UserMaimaiBestScores {
        var seen = Set<CFQChartKey>()
        seen.reserveCapacity(min(best.count, validChartKeys.count))
        var result: UserMaimaiBestScores = []
        result.reserveCapacity(best.count)
        for entry in best {
            guard let song = entry.associatedSong else { continue }
            let key = CFQChartKey(musicId: song.musicId, levelIndex: entry.levelIndex)
            guard validChartKeys.contains(key), seen.insert(key).inserted else { continue }
            result.append(entry)
        }
        return result
    }

    init(songs: [MaimaiSongData], best: UserMaimaiBestScores) {
        let levelStrings = Self.maiLevelStrings
        let levelCount = levelStrings.count
        let levelIndexMap = LevelStrings.indexByString

        var chartsByLevel: [[CFQMaimaiChartRef]] = Array(repeating: [], count: levelCount)
        var bucketByKey: [CFQChartKey: Int] = [:]
        bucketByKey.reserveCapacity(songs.count * 5)

        for song in songs where Self.isRegularSong(song) {
            for (levelIndex, level) in song.level.enumerated() {
                guard let bucketIndex = levelIndexMap[level] else { continue }
                let key = CFQChartKey(musicId: song.musicId, levelIndex: levelIndex)
                guard bucketByKey[key] == nil else { continue }
                bucketByKey[key] = bucketIndex
                chartsByLevel[bucketIndex].append(CFQMaimaiChartRef(song: song, levelIndex: levelIndex))
            }
        }

        var bestByLevel: [UserMaimaiBestScores] = Array(repeating: [], count: levelCount)
        for entry in best {
            guard let song = entry.associatedSong else { continue }
            let key = CFQChartKey(musicId: song.musicId, levelIndex: entry.levelIndex)
            guard let bucketIndex = bucketByKey[key] else { continue }
            bestByLevel[bucketIndex].append(entry)
        }

        self.levels = (0..<levelCount).map { index in
            CFQMaimaiLevelRecord(
                levelString: levelStrings[index],
                charts: chartsByLevel[index],
                levelBest: bestByLevel[index]
            )
        }
    }

    init() {}
}

/// Same per-chart semantics as `CFQMaimaiLevelRecords`; grades follow `ChunithmScoreBuckets.rankIndex`.
struct CFQChunithmLevelRecords: Codable {
    /// 24 levels: `1`...`15` with `+` for 7...14, then `15+`.
    static let chuLevelStrings: [String] = LevelStrings.chunithm

    var levels: [CFQChunithmLevelRecord] = []

    struct CFQChunithmLevelRecord: Codable {
        struct CFQChunithmGradeRecord: Codable {
            var count: Int = 0
            var songs: UserChunithmBestScores = []

            init(songs: UserChunithmBestScores) {
                self.songs = songs
                self.count = songs.count
            }
        }

        var count: Int = 0
        var levelString: String = ""
        var grades: [CFQChunithmGradeRecord] = []
        var noRecordCharts: [CFQChunithmChartRef] = []
        var ratios: [Double] = []

        var playedCount: Int { grades.reduce(0) { $0 + $1.count } }
        var unplayedRatio: Double { count > 0 ? Double(noRecordCharts.count) / Double(count) : 0 }

        private enum CodingKeys: String, CodingKey {
            case count, levelString, grades, noRecordCharts, ratios
        }

        /// Lenient on purpose: caches written by older builds lack `grades` and `noRecordCharts`.
        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            count = try container.decodeIfPresent(Int.self, forKey: .count) ?? 0
            levelString = try container.decodeIfPresent(String.self, forKey: .levelString) ?? ""
            grades = try container.decodeIfPresent([CFQChunithmGradeRecord].self, forKey: .grades) ?? []
            noRecordCharts = try container.decodeIfPresent([CFQChunithmChartRef].self, forKey: .noRecordCharts) ?? []
            ratios = try container.decodeIfPresent([Double].self, forKey: .ratios) ?? []
        }

        init(level: String, best: UserChunithmBestScores, songData: [ChunithmMusicData]) {
            var charts: [CFQChunithmChartRef] = []
            for song in songData {
                for levelIndex in 0...4 where CFQChunithmLevelRecords.chartLevel(for: song, levelIndex: levelIndex) == level {
                    charts.append(CFQChunithmChartRef(song: song, levelIndex: levelIndex))
                }
            }
            let levelBest = best.filter { entry in
                guard let song = entry.associatedSong else { return false }
                return CFQChunithmLevelRecords.chartLevel(for: song, levelIndex: entry.levelIndex) == level
            }
            self.init(levelString: level, charts: charts, levelBest: levelBest)
        }

        init(levelString: String, charts: [CFQChunithmChartRef], levelBest: UserChunithmBestScores) {
            self.levelString = levelString
            self.count = charts.count

            let universe = Set(charts.map { CFQChartKey(musicId: $0.song.musicID, levelIndex: $0.levelIndex) })
            var played = Set<CFQChartKey>()
            var gradeBuckets: [UserChunithmBestScores] = Array(repeating: [], count: ChunithmScoreBuckets.rankNames.count)
            for entry in levelBest {
                guard let song = entry.associatedSong else { continue }
                let key = CFQChartKey(musicId: song.musicID, levelIndex: entry.levelIndex)
                guard universe.contains(key), played.insert(key).inserted else { continue }
                gradeBuckets[ChunithmScoreBuckets.rankIndex(score: entry.score)].append(entry)
            }
            self.noRecordCharts = charts.filter {
                !played.contains(CFQChartKey(musicId: $0.song.musicID, levelIndex: $0.levelIndex))
            }
            self.grades = gradeBuckets.map { CFQChunithmGradeRecord(songs: $0) }
            self.ratios = self.grades.map { count > 0 ? Double($0.count) / Double(count) : 0 }
        }
    }

    /// Enabled regular BASIC...ULTIMA chart keys in the 24-level table (excludes disabled charts and WORLD'S END).
    static func validChartKeys(from songs: [ChunithmMusicData]) -> Set<CFQChartKey> {
        var keys = Set<CFQChartKey>()
        keys.reserveCapacity(songs.count * 5)
        for song in songs {
            for levelIndex in 0...4 where chartLevel(for: song, levelIndex: levelIndex) != nil {
                keys.insert(CFQChartKey(musicId: song.musicID, levelIndex: levelIndex))
            }
        }
        return keys
    }

    /// Deduplicates `best` by chart key and keeps only entries matching `validChartKeys`.
    static func filteredBest(_ best: UserChunithmBestScores, validChartKeys: Set<CFQChartKey>) -> UserChunithmBestScores {
        var seen = Set<CFQChartKey>()
        seen.reserveCapacity(min(best.count, validChartKeys.count))
        var result: UserChunithmBestScores = []
        result.reserveCapacity(best.count)
        for entry in best {
            guard let song = entry.associatedSong else { continue }
            let key = CFQChartKey(musicId: song.musicID, levelIndex: entry.levelIndex)
            guard validChartKeys.contains(key), seen.insert(key).inserted else { continue }
            result.append(entry)
        }
        return result
    }

    init(songs: [ChunithmMusicData], best: UserChunithmBestScores) {
        let levelStrings = Self.chuLevelStrings
        let levelCount = levelStrings.count
        let levelIndexMap = LevelStrings.chunithmIndexByString

        var chartsByLevel: [[CFQChunithmChartRef]] = Array(repeating: [], count: levelCount)
        var bucketByKey: [CFQChartKey: Int] = [:]
        bucketByKey.reserveCapacity(songs.count * 5)

        for song in songs {
            for levelIndex in 0...4 {
                guard let level = Self.chartLevel(for: song, levelIndex: levelIndex),
                      let bucketIndex = levelIndexMap[level] else {
                    continue
                }
                let key = CFQChartKey(musicId: song.musicID, levelIndex: levelIndex)
                guard bucketByKey[key] == nil else { continue }
                bucketByKey[key] = bucketIndex
                chartsByLevel[bucketIndex].append(CFQChunithmChartRef(song: song, levelIndex: levelIndex))
            }
        }

        var bestByLevel: [UserChunithmBestScores] = Array(repeating: [], count: levelCount)
        for entry in best {
            guard let song = entry.associatedSong else { continue }
            let key = CFQChartKey(musicId: song.musicID, levelIndex: entry.levelIndex)
            guard let bucketIndex = bucketByKey[key] else { continue }
            bestByLevel[bucketIndex].append(entry)
        }

        self.levels = (0..<levelCount).map { index in
            CFQChunithmLevelRecord(
                levelString: levelStrings[index],
                charts: chartsByLevel[index],
                levelBest: bestByLevel[index]
            )
        }
    }

    init() {}

    /// Enabled BASIC...ULTIMA charts in the 24-level table only (levelIndex 0...4); disabled, invalid, and WORLD'S END return nil.
    fileprivate static func chartLevel(for song: ChunithmMusicData, levelIndex: Int) -> String? {
        guard (0...4).contains(levelIndex) else { return nil }
        let chart = song.charts.getChartFromIndex(levelIndex)
        guard chart.enabled, LevelStrings.chunithmIndexByString[chart.level] != nil else { return nil }
        return chart.level
    }
}
