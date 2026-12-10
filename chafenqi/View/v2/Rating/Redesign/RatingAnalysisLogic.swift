//
//  RatingAnalysisLogic.swift
//  chafenqi
//
//  Pure calculation helpers for the Rating analysis page: next-grade tips, push-mode ordering,
//  composition bar widths and candidate selection. No UI, no network.
//

import Foundation

struct RatingGainTip: Equatable {
    let grade: String
    let gain: Double
}

/// Four segments of the composition bar, expressed as fractions of the bar width (sum is 1).
struct RatingCompWidths: Equatable {
    let old: Double
    let oldPotential: Double
    let new: Double
    let newPotential: Double
}

enum RatingCornerBadgeStyle: Equatable {
    case fc, ap, apPlus
}

enum RatingAnalysisLogic {
    static let maimaiGradeSteps: [(grade: String, threshold: Double)] = [
        ("S", 97.0), ("S+", 98.0), ("SS", 99.0), ("SS+", 99.5), ("SSS", 100.0), ("SSS+", 100.5),
    ]
    static let chunithmGradeSteps: [(grade: String, threshold: Int)] = [
        ("S", 975_000), ("S+", 990_000), ("SS", 1_000_000), ("SS+", 1_005_000), ("SSS", 1_007_500), ("SSS+", 1_009_000),
    ]
    /// Each grey (potential) segment is at least this fraction of the bar, otherwise it is invisible.
    static let potentialMinFraction = 0.09
    static let candidateLimit = 10

    // MARK: - Rounding

    /// Truncates to 0.01 with a small tolerance against binary floating point noise.
    static func truncate2(_ value: Double) -> Double {
        ((value * 100) + 1e-9).rounded(.down) / 100
    }

    // MARK: - Single chart rating

    private struct MaimaiCalculator: CFQMaimaiCalculatable {
        var rateString: String { "" }
        var rating: Int { 0 }
        var status: String { "" }
    }

    private struct ChunithmCalculator: CFQChunithmCalculatable {
        var rating: Double { 0 }
        var grade: String { "" }
        var status: String { "" }
    }

    static func maimaiRating(constant: Double, achievements: Double) -> Int {
        MaimaiCalculator().getRating(constant: constant, achievements: achievements)
    }

    static func chunithmRating(constant: Double, score: Int) -> Double {
        ChunithmCalculator().getRating(constant: constant, score: score)
    }

    // MARK: - Tips

    /// First grade above the current achievement that raises the chart rating.
    static func maimaiNextGain(constant: Double, achievements: Double) -> RatingGainTip? {
        let current = maimaiRating(constant: constant, achievements: achievements)
        for step in maimaiGradeSteps where step.threshold > achievements {
            let gain = maimaiRating(constant: constant, achievements: step.threshold) - current
            if gain > 0 { return RatingGainTip(grade: step.grade, gain: Double(gain)) }
        }
        return nil
    }

    static func chunithmNextGain(constant: Double, score: Int) -> RatingGainTip? {
        let current = chunithmRating(constant: constant, score: score)
        for step in chunithmGradeSteps where step.threshold > score {
            let gain = truncate2(chunithmRating(constant: constant, score: step.threshold) - current)
            if gain > 0 { return RatingGainTip(grade: step.grade, gain: gain) }
        }
        return nil
    }

    /// First grade at which a candidate beats the floor of its B table; gain is relative to the floor.
    static func maimaiEntryTip(constant: Double, achievements: Double, floor: Int) -> RatingGainTip? {
        for step in maimaiGradeSteps where step.threshold > achievements {
            let rating = maimaiRating(constant: constant, achievements: step.threshold)
            if rating > floor { return RatingGainTip(grade: step.grade, gain: Double(rating - floor)) }
        }
        return nil
    }

    static func chunithmEntryTip(constant: Double, score: Int, floor: Double) -> RatingGainTip? {
        for step in chunithmGradeSteps where step.threshold > score {
            let gain = truncate2(chunithmRating(constant: constant, score: step.threshold) - floor)
            if gain > 0 { return RatingGainTip(grade: step.grade, gain: gain) }
        }
        return nil
    }

    // MARK: - Push mode ordering

    /// Indices sorted by gain descending; entries without a gain go last; ties keep the original order.
    static func boostOrder(gains: [Double?]) -> [Int] {
        gains.indices.sorted { lhs, rhs in
            switch (gains[lhs], gains[rhs]) {
            case let (l?, r?):
                return l != r ? l > r : lhs < rhs
            case (_?, nil):
                return true
            case (nil, _?):
                return false
            case (nil, nil):
                return lhs < rhs
            }
        }
    }

    // MARK: - Composition

    static func compBarWidths(oldSum: Double, newSum: Double, oldPotential: Double, newPotential: Double) -> RatingCompWidths {
        let all = oldSum + newSum + oldPotential + newPotential
        let denominator = all > 0 ? all : 1
        let oldPot = oldPotential > 0 ? max(oldPotential / denominator, potentialMinFraction) : 0
        let newPot = newPotential > 0 ? max(newPotential / denominator, potentialMinFraction) : 0
        let rest = 1 - oldPot - newPot
        let base = (oldSum + newSum) > 0 ? (oldSum + newSum) : 1
        return RatingCompWidths(
            old: oldSum / base * rest,
            oldPotential: oldPot,
            new: newSum / base * rest,
            newPotential: newPot
        )
    }

    /// Contribution of a summed potential to the total CHUNITHM rating (50 charts count).
    static func chunithmTotalContribution(_ potentialSum: Double) -> Double {
        truncate2(potentialSum / 50)
    }

    static func columnAverage(_ ratings: [Double]) -> Double {
        guard !ratings.isEmpty else { return 0 }
        return truncate2(ratings.reduce(0, +) / Double(ratings.count))
    }

    // MARK: - Grid corner badge

    static func cornerBadgeStyle(_ badge: String?) -> RatingCornerBadgeStyle? {
        switch badge {
        case "FC", "FC+": return .fc
        case "AP", "AJ": return .ap
        case "AP+", "AJC": return .apPlus
        default: return nil
        }
    }

    // MARK: - Candidates

    private struct ChartKey: Hashable {
        let musicId: Int
        let levelIndex: Int
        let type: String
    }

    static func maimaiCandidates(
        best: UserMaimaiBestScores,
        slice: UserMaimaiBestScores,
        isNew: Bool,
        limit: Int = candidateLimit
    ) -> UserMaimaiBestScores {
        let excluded = Set(slice.map { ChartKey(musicId: $0.musicId, levelIndex: $0.levelIndex, type: $0.type) })
        let rated = best.compactMap { entry -> (entry: UserMaimaiBestScoreEntry, rating: Int)? in
            guard let song = entry.associatedSong, song.basicInfo.isNew == isNew else { return nil }
            guard !excluded.contains(ChartKey(musicId: entry.musicId, levelIndex: entry.levelIndex, type: entry.type)) else { return nil }
            return (entry, entry.rating)
        }
        let sorted = rated.sorted { lhs, rhs in
            if lhs.rating != rhs.rating { return lhs.rating > rhs.rating }
            if lhs.entry.musicId != rhs.entry.musicId { return lhs.entry.musicId < rhs.entry.musicId }
            return lhs.entry.levelIndex < rhs.entry.levelIndex
        }
        return sorted.prefix(max(limit, 0)).map(\.entry)
    }

    /// The official site has no CHUNITHM new-song candidate page: derive it from the full best list,
    /// using the versions present in the current N20 table.
    static func chunithmNewCandidates(
        best: UserChunithmBestScores,
        new: [UserChunithmRatingListEntry],
        limit: Int = candidateLimit
    ) -> UserChunithmBestScores {
        let versions = Set(new.compactMap { $0.associatedBestEntry?.associatedSong?.from })
        guard !versions.isEmpty else { return [] }
        let inNew = Set(new.map { "\($0.musicId)-\($0.levelIndex)" })
        let rated = best.compactMap { entry -> (entry: UserChunithmBestScoreEntry, rating: Double)? in
            guard entry.levelIndex < 5,
                  let song = entry.associatedSong,
                  versions.contains(song.from),
                  !inNew.contains("\(entry.musicId)-\(entry.levelIndex)") else { return nil }
            return (entry, entry.rating)
        }
        let sorted = rated.sorted { lhs, rhs in
            if lhs.rating != rhs.rating { return lhs.rating > rhs.rating }
            if lhs.entry.musicId != rhs.entry.musicId { return lhs.entry.musicId < rhs.entry.musicId }
            return lhs.entry.levelIndex < rhs.entry.levelIndex
        }
        return sorted.prefix(max(limit, 0)).map(\.entry)
    }
}

/// Sequencing of push mode: rows move first, the "可 +x" tips appear afterwards (and vanish first on exit).
enum RatingBoostTransition {
    enum Target: Hashable { case isBoost, showsBoostTips }

    struct Step: Equatable {
        let target: Target
        let value: Bool
        /// Seconds after the tap before this step starts.
        let delay: Double
        /// Animation duration in seconds; 0 means no animation.
        let duration: Double
    }

    static func steps(enabling: Bool, reduceMotion: Bool) -> [Step] {
        if reduceMotion {
            return [
                Step(target: .isBoost, value: enabling, delay: 0, duration: 0),
                Step(target: .showsBoostTips, value: enabling, delay: 0, duration: 0)
            ]
        }
        if enabling {
            return [
                Step(target: .isBoost, value: true, delay: 0, duration: 0.35),
                Step(target: .showsBoostTips, value: true, delay: 0.55, duration: 0.2)
            ]
        }
        return [
            Step(target: .showsBoostTips, value: false, delay: 0, duration: 0.2),
            Step(target: .isBoost, value: false, delay: 0.2, duration: 0.35)
        ]
    }
}
