//
//  RatingAnalysisModels.swift
//  chafenqi
//
//  Row models and page data for the Rating analysis page.
//

import Foundation

enum RatingTab: Hashable {
    case old, new, candidates
}

enum RatingDisplayMode: Hashable {
    case list, gridRating, gridScore
}

enum RatingRowContext {
    case table
    case candidate(floor: Double)
}

struct RatingRowModel: Identifiable {
    let id: String
    let rank: Int
    let title: String
    let isDX: Bool
    let levelIndex: Int
    let constant: Double
    let ratingValue: Double
    let ratingText: String
    let scoreText: String
    let gridScoreText: String
    let judgeBadge: String?
    let syncBadge: String?
    let tip: RatingGainTip?
    let coverURL: URL?
    let maiSong: MaimaiSongData?
    let chuSong: ChunithmMusicData?
}

enum RatingRowBuilder {
    static func maimai(_ entry: UserMaimaiBestScoreEntry, rank: Int, context: RatingRowContext) -> RatingRowModel {
        let song = entry.associatedSong
        let constant = song?.constants[orNil: entry.levelIndex] ?? 0
        let rating = entry.rating
        let tip: RatingGainTip?
        if constant > 0 {
            switch context {
            case .table:
                tip = RatingAnalysisLogic.maimaiNextGain(constant: constant, achievements: entry.achievements)
            case .candidate(let floor):
                tip = RatingAnalysisLogic.maimaiEntryTip(
                    constant: constant, achievements: entry.achievements, floor: Int(floor.rounded(.down))
                )
            }
        } else {
            tip = nil
        }
        return RatingRowModel(
            id: "\(entry.musicId)-\(entry.levelIndex)-\(entry.type)",
            rank: rank,
            title: song?.title ?? "",
            isDX: entry.type.lowercased() == "dx",
            levelIndex: entry.levelIndex,
            constant: constant,
            ratingValue: Double(rating),
            ratingText: "\(rating)",
            scoreText: SongDetailLogic.formatMaimaiScore(entry.achievements),
            gridScoreText: String(format: "%.4f", entry.achievements),
            judgeBadge: SongDetailLogic.maimaiJudgeBadgeText(from: entry.judgeStatus),
            syncBadge: SongDetailLogic.maimaiSyncBadgeText(from: entry.syncStatus),
            tip: tip,
            coverURL: song?.coverURL,
            maiSong: song,
            chuSong: nil
        )
    }

    static func chunithm(_ entry: UserChunithmRatingListEntry, rank: Int, context: RatingRowContext) -> RatingRowModel {
        let best = entry.associatedBestEntry
        return chunithmRow(
            musicId: entry.musicId, levelIndex: entry.levelIndex, score: entry.score,
            judgeStatus: best?.judgeStatus ?? "", chainStatus: best?.chainStatus ?? "",
            song: best?.associatedSong, rating: entry.rating, rank: rank, context: context
        )
    }

    static func chunithm(best entry: UserChunithmBestScoreEntry, rank: Int, context: RatingRowContext) -> RatingRowModel {
        chunithmRow(
            musicId: entry.musicId, levelIndex: entry.levelIndex, score: entry.score,
            judgeStatus: entry.judgeStatus, chainStatus: entry.chainStatus,
            song: entry.associatedSong, rating: entry.rating, rank: rank, context: context
        )
    }

    private static func chunithmRow(
        musicId: Int, levelIndex: Int, score: Int, judgeStatus: String, chainStatus: String,
        song: ChunithmMusicData?, rating: Double, rank: Int, context: RatingRowContext
    ) -> RatingRowModel {
        let constant = song?.charts.constants[orNil: levelIndex] ?? 0
        let tip: RatingGainTip?
        if constant > 0 {
            switch context {
            case .table:
                tip = RatingAnalysisLogic.chunithmNextGain(constant: constant, score: score)
            case .candidate(let floor):
                tip = RatingAnalysisLogic.chunithmEntryTip(constant: constant, score: score, floor: floor)
            }
        } else {
            tip = nil
        }
        let formattedScore = SongDetailLogic.formatChunithmScore(score)
        return RatingRowModel(
            id: "\(musicId)-\(levelIndex)-chunithm",
            rank: rank,
            title: song?.title ?? "",
            isDX: false,
            levelIndex: levelIndex,
            constant: constant,
            ratingValue: rating,
            ratingText: String(format: "%.2f", RatingAnalysisLogic.truncate2(rating)),
            scoreText: formattedScore,
            gridScoreText: formattedScore,
            judgeBadge: SongDetailLogic.chunithmJudgeBadgeText(from: judgeStatus, compact: true),
            syncBadge: SongDetailLogic.chunithmChainBadgeText(from: chainStatus, compact: true),
            tip: tip,
            coverURL: song?.coverURL,
            maiSong: nil,
            chuSong: song
        )
    }
}

/// One B table part (e.g. old B35) plus its candidates.
struct RatingGroup {
    let name: String
    let short: String
    let cap: Int
    let rows: [RatingRowModel]
    /// Empty while the table is not full.
    let candidates: [RatingRowModel]

    var isFull: Bool { rows.count >= cap }
    var floor: Double? { rows.last?.ratingValue }
    var sum: Double { rows.reduce(0) { $0 + $1.ratingValue } }
    /// Sum of the next-grade gains of all rows.
    var potential: Double {
        let total = rows.reduce(0) { $0 + ($1.tip?.gain ?? 0) }
        return RatingAnalysisLogic.truncate2(total)
    }
}

struct RatingPageData {
    let isMaimai: Bool
    let totalText: String
    let old: RatingGroup
    let new: RatingGroup

    var isEmpty: Bool { old.rows.isEmpty && new.rows.isEmpty }

    @MainActor
    static func make(user: CFQNUser) -> RatingPageData {
        if user.currentMode == 1 {
            return makeMaimai(user: user)
        }
        return makeChunithm(user: user)
    }

    @MainActor
    private static func makeMaimai(user: CFQNUser) -> RatingPageData {
        let custom = user.maimai.custom
        func group(name: String, short: String, cap: Int, slice: UserMaimaiBestScores, isNew: Bool) -> RatingGroup {
            let rows = slice.enumerated().map { RatingRowBuilder.maimai($1, rank: $0 + 1, context: .table) }
            var candidates: [RatingRowModel] = []
            if rows.count >= cap, let floor = rows.last?.ratingValue {
                let entries = RatingAnalysisLogic.maimaiCandidates(best: user.maimai.best, slice: slice, isNew: isNew)
                candidates = entries.enumerated().map {
                    RatingRowBuilder.maimai($1, rank: cap + $0 + 1, context: .candidate(floor: floor))
                }
            }
            return RatingGroup(name: name, short: short, cap: cap, rows: rows, candidates: candidates)
        }
        return RatingPageData(
            isMaimai: true,
            totalText: "\(custom.rawRating)",
            old: group(name: "旧曲 B35", short: "B35", cap: 35, slice: custom.pastSlice, isNew: false),
            new: group(name: "新曲 B15", short: "B15", cap: 15, slice: custom.currentSlice, isNew: true)
        )
    }

    @MainActor
    private static func makeChunithm(user: CFQNUser) -> RatingPageData {
        let list = user.chunithm.rating
        let oldRows = list.best.enumerated().map { RatingRowBuilder.chunithm($1, rank: $0 + 1, context: .table) }
        let newRows = list.new.enumerated().map { RatingRowBuilder.chunithm($1, rank: $0 + 1, context: .table) }

        var oldCandidates: [RatingRowModel] = []
        if oldRows.count >= 30, let floor = oldRows.last?.ratingValue {
            oldCandidates = list.candidate.enumerated().map {
                RatingRowBuilder.chunithm($1, rank: 30 + $0 + 1, context: .candidate(floor: floor))
            }
        }
        var newCandidates: [RatingRowModel] = []
        if newRows.count >= 20, let floor = newRows.last?.ratingValue {
            let entries = RatingAnalysisLogic.chunithmNewCandidates(best: user.chunithm.best, new: list.new)
            newCandidates = entries.enumerated().map {
                RatingRowBuilder.chunithm(best: $1, rank: 20 + $0 + 1, context: .candidate(floor: floor))
            }
        }
        return RatingPageData(
            isMaimai: false,
            totalText: String(format: "%.2f", user.chunithm.info.last?.rating ?? 0),
            old: RatingGroup(name: "旧曲 B30", short: "B30", cap: 30, rows: oldRows, candidates: oldCandidates),
            new: RatingGroup(name: "新曲 N20", short: "N20", cap: 20, rows: newRows, candidates: newCandidates)
        )
    }
}
