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
    static let all: [String] = {
        var strings = [String]()
        strings.reserveCapacity(23)
        for i in 1...15 {
            strings.append("\(i)")
            if (7...14).contains(i) {
                strings.append("\(i)+")
            }
        }
        return strings
    }()

    static let indexByString: [String: Int] = Dictionary(
        uniqueKeysWithValues: all.enumerated().map { ($1, $0) }
    )
}

private enum LevelBuckets {
    static func addSong<Song>(
        _ song: Song,
        level: String,
        seenMask: inout UInt64,
        to buckets: inout [[Song]]
    ) {
        guard let bucketIndex = LevelStrings.indexByString[level] else { return }
        let bit = UInt64(1) << bucketIndex
        if (seenMask & bit) == 0 {
            seenMask |= bit
            buckets[bucketIndex].append(song)
        }
    }
}

struct CFQMaimaiLevelRecords: Codable {
    static let clearAchievements = [100.5...101.00, 100.0...100.4999, 99.5...99.9999, 99.0...99.4999, 98.0...98.9999, 97.0...97.9999, 0.0...96.9999]
    static let maiLevelStrings: [String] = LevelStrings.all
    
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
        var noRecordSongs: [MaimaiSongData] = []
        var ratios: [Double] = []
        
        init(index: Int, best: UserMaimaiBestScores, songData: [MaimaiSongData]) {
            let levelString = CFQMaimaiLevelRecords.maiLevelStrings[index]
            var levelBest: UserMaimaiBestScores = []
            var playedCoverIds: Set<Int> = []
            for entry in best {
                guard let song = entry.associatedSong,
                      let level = song.level[orNil: entry.levelIndex],
                      level == levelString else {
                    continue
                }
                levelBest.append(entry)
                playedCoverIds.insert(song.coverId)
            }
            let levelSongs = songData.filter { $0.level.contains(levelString) }
            self.init(
                levelString: levelString,
                levelSongs: levelSongs,
                levelBest: levelBest,
                playedCoverIds: playedCoverIds
            )
        }
        
        init(
            levelString: String,
            levelSongs: [MaimaiSongData],
            levelBest: UserMaimaiBestScores,
            playedCoverIds: Set<Int>
        ) {
            self.levelString = levelString
            self.noRecordSongs = levelSongs.filter { !playedCoverIds.contains($0.coverId) }
            
            let ranges = CFQMaimaiLevelRecords.clearAchievements
            var gradeBuckets: [UserMaimaiBestScores] = Array(repeating: [], count: ranges.count)
            for entry in levelBest {
                let achievements = entry.achievements
                for (gradeIndex, range) in ranges.enumerated() {
                    if range.contains(achievements) {
                        gradeBuckets[gradeIndex].append(entry)
                        break
                    }
                }
            }
            self.grades = gradeBuckets.map { CFQMaimaiGradeRecord(songs: $0) }
            self.count = levelSongs.count
            self.ratios = self.grades.map { Double($0.count) / Double(self.count) }
        }
    }
    
    var levels: [CFQMaimaiLevelRecord] = []
    
    init(songs: [MaimaiSongData], best: UserMaimaiBestScores) {
        let levelStrings = Self.maiLevelStrings
        let levelCount = levelStrings.count
        let levelIndexMap = LevelStrings.indexByString
        
        var bestByLevel: [UserMaimaiBestScores] = Array(repeating: [], count: levelCount)
        var playedCoverIdsByLevel: [Set<Int>] = Array(repeating: [], count: levelCount)
        
        for entry in best {
            guard let song = entry.associatedSong,
                  let level = song.level[orNil: entry.levelIndex],
                  let bucketIndex = levelIndexMap[level] else {
                continue
            }
            bestByLevel[bucketIndex].append(entry)
            playedCoverIdsByLevel[bucketIndex].insert(song.coverId)
        }
        
        var songsByLevel: [[MaimaiSongData]] = Array(repeating: [], count: levelCount)
        precondition(levelCount <= 64, "Level bitmask expects <= 64 levels")
        for song in songs {
            var seenMask: UInt64 = 0
            for level in song.level {
                LevelBuckets.addSong(song, level: level, seenMask: &seenMask, to: &songsByLevel)
            }
        }
        
        self.levels = (0..<levelCount).map { index in
            CFQMaimaiLevelRecord(
                levelString: levelStrings[index],
                levelSongs: songsByLevel[index],
                levelBest: bestByLevel[index],
                playedCoverIds: playedCoverIdsByLevel[index]
            )
        }
    }
    
    init() {}
}

struct CFQChunithmLevelRecords: Codable {
    static let chuLevelStrings: [String] = LevelStrings.all
    
    var levels: [CFQChunithmLevelRecord] = []
    
    struct CFQChunithmLevelRecord: Codable {
        var count: Int = 0
        var levelString: String = ""
        // var grades: [CFQMaimaiGradeRecord] = []
        var noRecordSongs: [ChunithmMusicData] = []
        var ratios: [Double] = []
        
        init(level: String, best: UserChunithmBestScores, songData: [ChunithmMusicData]) {
            var playedMusicIds: Set<Int> = []
            for entry in best {
                guard let song = entry.associatedSong,
                      let entryLevel = CFQChunithmLevelRecords.chartLevel(for: song, levelIndex: entry.levelIndex),
                      entryLevel == level else {
                    continue
                }
                playedMusicIds.insert(song.musicID)
            }
            let levelSongs = songData.filter { song in
                song.charts.basic.level == level
                    || song.charts.advanced.level == level
                    || song.charts.expert.level == level
                    || song.charts.master.level == level
                    || song.charts.ultima.level == level
            }
            self.init(levelString: level, levelSongs: levelSongs, playedMusicIds: playedMusicIds)
        }
        
        init(levelString: String, levelSongs: [ChunithmMusicData], playedMusicIds: Set<Int>) {
            self.levelString = levelString
            self.noRecordSongs = levelSongs.filter { !playedMusicIds.contains($0.musicID) }
        }
    }
    
    init(songs: [ChunithmMusicData], best: UserChunithmBestScores) {
        let levelStrings = Self.chuLevelStrings
        let levelCount = levelStrings.count
        let levelIndexMap = LevelStrings.indexByString
        
        var playedMusicIdsByLevel: [Set<Int>] = Array(repeating: [], count: levelCount)
        for entry in best {
            guard let song = entry.associatedSong,
                  let level = Self.chartLevel(for: song, levelIndex: entry.levelIndex),
                  let bucketIndex = levelIndexMap[level] else {
                continue
            }
            playedMusicIdsByLevel[bucketIndex].insert(song.musicID)
        }
        
        var songsByLevel: [[ChunithmMusicData]] = Array(repeating: [], count: levelCount)
        precondition(levelCount <= 64, "Level bitmask expects <= 64 levels")
        for song in songs {
            var seenMask: UInt64 = 0
            LevelBuckets.addSong(song, level: song.charts.basic.level, seenMask: &seenMask, to: &songsByLevel)
            LevelBuckets.addSong(song, level: song.charts.advanced.level, seenMask: &seenMask, to: &songsByLevel)
            LevelBuckets.addSong(song, level: song.charts.expert.level, seenMask: &seenMask, to: &songsByLevel)
            LevelBuckets.addSong(song, level: song.charts.master.level, seenMask: &seenMask, to: &songsByLevel)
            LevelBuckets.addSong(song, level: song.charts.ultima.level, seenMask: &seenMask, to: &songsByLevel)
        }
        
        self.levels = (0..<levelCount).map { index in
            CFQChunithmLevelRecord(
                levelString: levelStrings[index],
                levelSongs: songsByLevel[index],
                playedMusicIds: playedMusicIdsByLevel[index]
            )
        }
    }
    
    init() {}
    
    private static func chartLevel(for song: ChunithmMusicData, levelIndex: Int) -> String? {
        switch levelIndex {
        case 0: return song.charts.basic.level
        case 1: return song.charts.advanced.level
        case 2: return song.charts.expert.level
        case 3: return song.charts.master.level
        case 4: return song.charts.ultima.level
        default: return nil
        }
    }
}

