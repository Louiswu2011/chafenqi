//
//  UserMaimaiBestScoreEntry.swift
//  chafenqi
//
//  Created by 刘易斯 on 2024/12/05.
//

import Foundation

struct UserMaimaiBestScoreEntry: Codable, Hashable, Equatable {
    let musicId: Int
    let levelIndex: Int
    let type: String
    let achievements: Double
    let dxScore: Int
    let judgeStatus: String
    let syncStatus: String
    let lastModified: Int
    
    var associatedSong: MaimaiSongData?
}

struct UserMaimaiRecentScoreEntry: Codable, Hashable, Equatable {
    let timestamp: Int
    let musicId: Int
    let difficulty: String
    let type: String
    let achievements: Double
    let newRecord: Bool
    let dxScore: Int
    let judgeStatus: String
    let syncStatus: String
    let noteTap: Array<String>
    let noteHold: Array<String>
    let noteSlide: Array<String>
    let noteTouch: Array<String>
    let noteBreak: Array<String>
    let maxCombo: String
    let maxSync: String
    let players: Array<String>
    
    var associatedSong: MaimaiSongData?
}

extension UserMaimaiRecentScoreEntry {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        timestamp = try container.decode(Int.self, forKey: .timestamp)
        musicId = try container.decode(Int.self, forKey: .musicId)
        difficulty = try container.decode(String.self, forKey: .difficulty)
        type = try container.decode(String.self, forKey: .type)
        achievements = try container.decode(Double.self, forKey: .achievements)
        newRecord = try container.decode(Bool.self, forKey: .newRecord)
        judgeStatus = try container.decode(String.self, forKey: .judgeStatus)
        syncStatus = try container.decode(String.self, forKey: .syncStatus)
        noteTap = try container.decode([String].self, forKey: .noteTap)
        noteHold = try container.decode([String].self, forKey: .noteHold)
        noteSlide = try container.decode([String].self, forKey: .noteSlide)
        noteTouch = try container.decode([String].self, forKey: .noteTouch)
        noteBreak = try container.decode([String].self, forKey: .noteBreak)
        maxCombo = try container.decode(String.self, forKey: .maxCombo)
        maxSync = try container.decode(String.self, forKey: .maxSync)
        players = try container.decode([String].self, forKey: .players)
        associatedSong = try container.decodeIfPresent(MaimaiSongData.self, forKey: .associatedSong)
        dxScore = Self.resolvedDXScore(
            try container.decode(Int.self, forKey: .dxScore), achievements: achievements, type: type,
            noteTap: noteTap, noteHold: noteHold, noteSlide: noteSlide, noteTouch: noteTouch, noteBreak: noteBreak
        )
    }

    static func resolvedDXScore(
        _ dxScore: Int, achievements: Double, type: String,
        noteTap: [String], noteHold: [String], noteSlide: [String], noteTouch: [String], noteBreak: [String]
    ) -> Int {
        guard dxScore == 0, achievements > 0 else { return dxScore }

        let rows = [("TAP", noteTap), ("HOLD", noteHold), ("SLIDE", noteSlide), ("TOUCH", noteTouch), ("BREAK", noteBreak)]
        let weights = [3, 2, 1, 0, 0] // Critical Perfect, Perfect, Great, Good, Miss
        let placeholders = ["", "-", "―", "—"]
        var score = 0

        for (label, row) in rows {
            var judgments = row.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            if judgments.count == weights.count + 1, judgments.first == label {
                judgments.removeFirst()
            }

            let isPlaceholder = judgments.allSatisfy { placeholders.contains($0) }
            // Standard charts may have an empty TOUCH row or store it as a single blank cell.
            if label == "TOUCH", type.uppercased() == "SD", judgments.count <= 1, isPlaceholder { continue }
            guard judgments.count == weights.count else { return dxScore }
            if isPlaceholder { continue }

            for (judgment, weight) in zip(judgments, weights) {
                guard let count = Int(judgment), count >= 0 else { return dxScore }
                let (points, pointsOverflow) = count.multipliedReportingOverflow(by: weight)
                let (total, totalOverflow) = score.addingReportingOverflow(points)
                guard !pointsOverflow, !totalOverflow else { return dxScore }
                score = total
            }
        }

        return score
    }
}

struct UserMaimaiPlayerInfoEntry: Codable {
    let timestamp: Int
    var nickname: String
    let trophy: String
    let rating: Int
    let maxRating: Int
    let stars: Int
    let charUrl: String
    let gradeUrl: String
    let playCount: Int
    let stats: String
}

typealias UserMaimaiBestScores = [UserMaimaiBestScoreEntry]
typealias UserMaimaiRecentScores = [UserMaimaiRecentScoreEntry]
typealias UserMaimaiPlayerInfos = [UserMaimaiPlayerInfoEntry]
