//
//  CFQUserCache.swift
//  chafenqi
//

import Foundation

enum CFQUserCache {
    struct MaimaiBestEntry: Codable {
        let musicId: Int
        let levelIndex: Int
        let type: String
        let achievements: Double
        let dxScore: Int
        let judgeStatus: String
        let syncStatus: String
        let lastModified: Int

        init(_ entry: UserMaimaiBestScoreEntry) {
            self.musicId = entry.musicId
            self.levelIndex = entry.levelIndex
            self.type = entry.type
            self.achievements = entry.achievements
            self.dxScore = entry.dxScore
            self.judgeStatus = entry.judgeStatus
            self.syncStatus = entry.syncStatus
            self.lastModified = entry.lastModified
        }

        func toEntry() -> UserMaimaiBestScoreEntry {
            UserMaimaiBestScoreEntry(
                musicId: musicId,
                levelIndex: levelIndex,
                type: type,
                achievements: achievements,
                dxScore: dxScore,
                judgeStatus: judgeStatus,
                syncStatus: syncStatus,
                lastModified: lastModified,
                associatedSong: nil
            )
        }
    }

    struct MaimaiRecentEntry: Codable {
        let timestamp: Int
        let musicId: Int
        let difficulty: String
        let type: String
        let achievements: Double
        let newRecord: Bool
        let dxScore: Int
        let judgeStatus: String
        let syncStatus: String
        let noteTap: [String]
        let noteHold: [String]
        let noteSlide: [String]
        let noteTouch: [String]
        let noteBreak: [String]
        let maxCombo: String
        let maxSync: String
        let players: [String]

        init(_ entry: UserMaimaiRecentScoreEntry) {
            self.timestamp = entry.timestamp
            self.musicId = entry.musicId
            self.difficulty = entry.difficulty
            self.type = entry.type
            self.achievements = entry.achievements
            self.newRecord = entry.newRecord
            self.dxScore = entry.dxScore
            self.judgeStatus = entry.judgeStatus
            self.syncStatus = entry.syncStatus
            self.noteTap = entry.noteTap
            self.noteHold = entry.noteHold
            self.noteSlide = entry.noteSlide
            self.noteTouch = entry.noteTouch
            self.noteBreak = entry.noteBreak
            self.maxCombo = entry.maxCombo
            self.maxSync = entry.maxSync
            self.players = entry.players
        }

        func toEntry() -> UserMaimaiRecentScoreEntry {
            UserMaimaiRecentScoreEntry(
                timestamp: timestamp,
                musicId: musicId,
                difficulty: difficulty,
                type: type,
                achievements: achievements,
                newRecord: newRecord,
                dxScore: UserMaimaiRecentScoreEntry.resolvedDXScore(
                    dxScore, achievements: achievements, type: type,
                    noteTap: noteTap, noteHold: noteHold, noteSlide: noteSlide, noteTouch: noteTouch, noteBreak: noteBreak
                ),
                judgeStatus: judgeStatus,
                syncStatus: syncStatus,
                noteTap: noteTap,
                noteHold: noteHold,
                noteSlide: noteSlide,
                noteTouch: noteTouch,
                noteBreak: noteBreak,
                maxCombo: maxCombo,
                maxSync: maxSync,
                players: players,
                associatedSong: nil
            )
        }
    }

    struct MaimaiCachePayload: Codable {
        let nickname: String
        let info: UserMaimaiPlayerInfos
        let best: [MaimaiBestEntry]
        let recent: [MaimaiRecentEntry]
        let extra: UserMaimaiExtra
        let isNotEmpty: Bool

        init(_ maimai: CFQNUser.Maimai) {
            self.nickname = maimai.nickname
            self.info = maimai.info
            self.best = maimai.best.map(MaimaiBestEntry.init)
            self.recent = maimai.recent.map(MaimaiRecentEntry.init)
            self.extra = maimai.extra
            self.isNotEmpty = maimai.isNotEmpty
        }

        func toMaimai() -> CFQNUser.Maimai {
            var maimai = CFQNUser.Maimai()
            maimai.nickname = nickname
            maimai.info = info
            maimai.best = best.map { $0.toEntry() }
            maimai.recent = recent.map { $0.toEntry() }
            maimai.extra = extra
            maimai.isNotEmpty = isNotEmpty
            return maimai
        }
    }

    struct ChunithmBestEntry: Codable {
        let musicId: Int
        let levelIndex: Int
        let score: Int
        let rankIndex: Int
        let clearStatus: String
        let judgeStatus: String
        let chainStatus: String
        let lastModified: Int

        init(_ entry: UserChunithmBestScoreEntry) {
            self.musicId = entry.musicId
            self.levelIndex = entry.levelIndex
            self.score = entry.score
            self.rankIndex = entry.rankIndex
            self.clearStatus = entry.clearStatus
            self.judgeStatus = entry.judgeStatus
            self.chainStatus = entry.chainStatus
            self.lastModified = entry.lastModified
        }

        func toEntry() -> UserChunithmBestScoreEntry {
            UserChunithmBestScoreEntry(
                musicId: musicId,
                levelIndex: levelIndex,
                score: score,
                rankIndex: rankIndex,
                clearStatus: clearStatus,
                judgeStatus: judgeStatus,
                chainStatus: chainStatus,
                lastModified: lastModified,
                associatedSong: nil
            )
        }
    }

    struct ChunithmRecentEntry: Codable {
        let timestamp: Int
        let musicId: Int
        let difficulty: String
        let score: Int
        let newRecord: Bool
        let judgeCritical: Int
        let judgeJustice: Int
        let judgeAttack: Int
        let judgeMiss: Int
        let noteTap: String
        let noteHold: String
        let noteSlide: String
        let noteAir: String
        let noteFlick: String
        let rankIndex: Int
        let clearStatus: String
        let judgeStatus: String
        let chainStatus: String

        init(_ entry: UserChunithmRecentScoreEntry) {
            self.timestamp = entry.timestamp
            self.musicId = entry.musicId
            self.difficulty = entry.difficulty
            self.score = entry.score
            self.newRecord = entry.newRecord
            self.judgeCritical = entry.judgeCritical
            self.judgeJustice = entry.judgeJustice
            self.judgeAttack = entry.judgeAttack
            self.judgeMiss = entry.judgeMiss
            self.noteTap = entry.noteTap
            self.noteHold = entry.noteHold
            self.noteSlide = entry.noteSlide
            self.noteAir = entry.noteAir
            self.noteFlick = entry.noteFlick
            self.rankIndex = entry.rankIndex
            self.clearStatus = entry.clearStatus
            self.judgeStatus = entry.judgeStatus
            self.chainStatus = entry.chainStatus
        }

        func toEntry() -> UserChunithmRecentScoreEntry {
            UserChunithmRecentScoreEntry(
                timestamp: timestamp,
                musicId: musicId,
                difficulty: difficulty,
                score: score,
                newRecord: newRecord,
                judgeCritical: judgeCritical,
                judgeJustice: judgeJustice,
                judgeAttack: judgeAttack,
                judgeMiss: judgeMiss,
                noteTap: noteTap,
                noteHold: noteHold,
                noteSlide: noteSlide,
                noteAir: noteAir,
                noteFlick: noteFlick,
                rankIndex: rankIndex,
                clearStatus: clearStatus,
                judgeStatus: judgeStatus,
                chainStatus: chainStatus,
                associatedSong: nil
            )
        }
    }

    struct ChunithmRatingEntry: Codable {
        let index: Int
        let musicId: Int
        let score: Int
        let levelIndex: Int

        init(_ entry: UserChunithmRatingListEntry) {
            self.index = entry.index
            self.musicId = entry.musicId
            self.score = entry.score
            self.levelIndex = entry.levelIndex
        }

        func toEntry() -> UserChunithmRatingListEntry {
            UserChunithmRatingListEntry(
                index: index,
                musicId: musicId,
                score: score,
                levelIndex: levelIndex,
                associatedBestEntry: nil
            )
        }
    }

    struct ChunithmRatingPayload: Codable {
        let best: [ChunithmRatingEntry]
        let new: [ChunithmRatingEntry]
        let candidate: [ChunithmRatingEntry]

        init(_ list: UserChunithmRatingList) {
            self.best = list.best.map(ChunithmRatingEntry.init)
            self.new = list.new.map(ChunithmRatingEntry.init)
            self.candidate = list.candidate.map(ChunithmRatingEntry.init)
        }

        func toRatingList() -> UserChunithmRatingList {
            UserChunithmRatingList(
                best: best.map { $0.toEntry() },
                new: new.map { $0.toEntry() },
                candidate: candidate.map { $0.toEntry() }
            )
        }
    }

    struct ChunithmCachePayload: Codable {
        let nickname: String
        let info: UserChunithmPlayerInfos
        let best: [ChunithmBestEntry]
        let recent: [ChunithmRecentEntry]
        let rating: ChunithmRatingPayload
        let extra: UserChunithmExtra
        let isNotEmpty: Bool

        init(_ chunithm: CFQNUser.Chunithm) {
            self.nickname = chunithm.nickname
            self.info = chunithm.info
            self.best = chunithm.best.map(ChunithmBestEntry.init)
            self.recent = chunithm.recent.map(ChunithmRecentEntry.init)
            self.rating = ChunithmRatingPayload(chunithm.rating)
            self.extra = chunithm.extra
            self.isNotEmpty = chunithm.isNotEmpty
        }

        func toChunithm() -> CFQNUser.Chunithm {
            var chunithm = CFQNUser.Chunithm()
            chunithm.nickname = nickname
            chunithm.info = info
            chunithm.best = best.map { $0.toEntry() }
            chunithm.recent = recent.map { $0.toEntry() }
            chunithm.rating = rating.toRatingList()
            chunithm.extra = extra
            chunithm.isNotEmpty = isNotEmpty
            return chunithm
        }
    }


    struct Snapshot: Codable {
        let username: String
        let generation: String
        let maimai: MaimaiCachePayload
        let chunithm: ChunithmCachePayload
    }

    static let fileName = "user-scores.json"
    static let maimaiLegacyKey = "MaimaiCache"
    static let chunithmLegacyKey = "ChunithmCache"
    static let generationKey = "scoreCacheGeneration"

    static func removeLegacyCache(from defaults: UserDefaults) {
        defaults.removeObject(forKey: maimaiLegacyKey)
        defaults.removeObject(forKey: chunithmLegacyKey)
    }

    enum Migration {
        case alreadyOnDisk
        case fromPreferences(Data?)

        var data: Data? {
            guard case .fromPreferences(let data) = self else { return nil }
            return data
        }
    }

    static func load(
        file: URL, username: String, generation: String, legacyMaimai: Data?, legacyChunithm: Data?
    ) async throws -> (maimai: CFQNUser.Maimai, chunithm: CFQNUser.Chunithm, migration: Migration) {
        let decoder = JSONDecoder()
        let fileData: Data
        do {
            fileData = try Data(contentsOf: file)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            // Legacy values are only accepted while migrating an installation that has
            // never saved a combined snapshot for this account.
            guard let legacyMaimai, let legacyChunithm else { throw error }
            let snapshot = Snapshot(
                username: username, generation: generation,
                maimai: try decoder.decode(MaimaiCachePayload.self, from: legacyMaimai),
                chunithm: try decoder.decode(ChunithmCachePayload.self, from: legacyChunithm))
            return (snapshot.maimai.toMaimai(), snapshot.chunithm.toChunithm(), .fromPreferences(try? JSONEncoder().encode(snapshot)))
        }
        let snapshot = try decoder.decode(Snapshot.self, from: fileData)
        guard snapshot.username == username, snapshot.generation == generation else {
            throw CocoaError(.fileReadNoSuchFile)
        }
        return (snapshot.maimai.toMaimai(), snapshot.chunithm.toChunithm(), .alreadyOnDisk)
    }
}

enum CFQLocalJSON {
    static var directory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ChafenqiCache", isDirectory: true)
    }

    static func write(_ data: Data, to file: URL) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
    }
}
