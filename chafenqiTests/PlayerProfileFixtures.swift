//
//  PlayerProfileFixtures.swift
//  chafenqiTests
//
//  Shared builders for the player profile redesign tests.
//

import Foundation
@testable import chafenqi

enum ProfileFixtures {
    static func maiSong(
        _ id: Int,
        coverId: Int? = nil,
        type: String = "dx",
        genre: String = "Genre",
        levels: [String],
        isNew: Bool = false
    ) -> MaimaiSongData {
        MaimaiSongData(
            musicId: id,
            title: "Song \(id)",
            type: type,
            constants: levels.enumerated().map { Double($0.offset) + 1.0 },
            level: levels,
            charts: [],
            coverId: coverId ?? id,
            basicInfo: .init(title: "Song \(id)", artist: "Artist", genre: genre, bpm: 150, version: 1, isNew: isNew)
        )
    }

    static func maiBest(
        _ song: MaimaiSongData,
        levelIndex: Int,
        achievements: Double,
        judgeStatus: String = ""
    ) -> UserMaimaiBestScoreEntry {
        UserMaimaiBestScoreEntry(
            musicId: song.musicId,
            levelIndex: levelIndex,
            type: song.type,
            achievements: achievements,
            dxScore: 1000,
            judgeStatus: judgeStatus,
            syncStatus: "",
            lastModified: 1_700_000_000,
            associatedSong: song
        )
    }

    /// `levels` is `[basic, advanced, expert, master, ultima]`.
    static func chuSong(
        _ id: Int,
        levels: [String],
        worldsEndEnabled: Bool = false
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
                    enabled: worldsEndEnabled,
                    constant: 0,
                    level: "",
                    charter: nil,
                    wetype: worldsEndEnabled ? "狂" : nil,
                    wediff: worldsEndEnabled ? 3 : 0
                )
            )
        )
    }

    static func chuBest(
        _ song: ChunithmMusicData?,
        musicId: Int? = nil,
        levelIndex: Int,
        score: Int = 1_000_000,
        clearStatus: String = "clear",
        judgeStatus: String = ""
    ) -> UserChunithmBestScoreEntry {
        UserChunithmBestScoreEntry(
            musicId: musicId ?? song?.musicID ?? 0,
            levelIndex: levelIndex,
            score: score,
            rankIndex: 10,
            clearStatus: clearStatus,
            judgeStatus: judgeStatus,
            chainStatus: "",
            lastModified: 1_700_000_000,
            associatedSong: song
        )
    }

    static func chuRecent(_ song: ChunithmMusicData, timestamp: Int) -> UserChunithmRecentScoreEntry {
        UserChunithmRecentScoreEntry(
            timestamp: timestamp,
            musicId: song.musicID,
            difficulty: "master",
            score: 1_000_000,
            newRecord: false,
            judgeCritical: 0,
            judgeJustice: 0,
            judgeAttack: 0,
            judgeMiss: 0,
            noteTap: "",
            noteHold: "",
            noteSlide: "",
            noteAir: "",
            noteFlick: "",
            rankIndex: 10,
            clearStatus: "clear",
            judgeStatus: "",
            chainStatus: "",
            associatedSong: song
        )
    }

    static func approx(_ a: Double, _ b: Double, tolerance: Double = 1e-9) -> Bool {
        abs(a - b) < tolerance
    }
}
