//
//  GlobalLeaderboardLogic.swift
//  chafenqi
//
//  Pure logic behind the national leaderboard page (G5 / L1): segments, row mapping,
//  paging, server rank conversion, the pinned "my rank" bar and in-list search.
//

import Foundation

// MARK: - 1. Segments

enum GlobalLeaderboardKind: Int, CaseIterable, Identifiable, Hashable, Sendable {
    case rating = 0
    case total = 1
    case played = 2
    case first = 3

    var id: Int { rawValue }

    /// Maps the `initialTab` index used by the home cards; out-of-range values are clamped.
    init(initialTab: Int) {
        self = GlobalLeaderboardKind(rawValue: min(max(initialTab, 0), 3)) ?? .rating
    }

    func title(isMaimai: Bool) -> String {
        switch self {
        case .rating: return "Rating"
        case .total: return isMaimai ? "总达成率" : "总分"
        case .played: return "游玩曲目"
        case .first: return "榜一数"
        }
    }

    var updateCaption: String {
        self == .first ? "每小时更新" : "实时更新"
    }

    func unit(isMaimai: Bool) -> String {
        switch self {
        case .rating: return ""
        case .total: return isMaimai ? "%" : ""
        case .played, .first: return "首"
        }
    }

    /// Explanation shown when the board itself has no rows.
    var emptyBoardDescription: String {
        self == .first ? "还没有玩家取得单曲第一" : "完成传分后即会出现在排行榜中"
    }

    func formatted(_ value: Double, isMaimai: Bool) -> String {
        switch self {
        case .rating:
            return isMaimai
                ? HomeRedesignFormatting.groupedInteger(Int(value.rounded()))
                : HomeRedesignFormatting.groupedDecimal(value, fractionDigits: 2)
        case .total:
            return isMaimai
                ? HomeRedesignFormatting.groupedDecimal(value, fractionDigits: 4)
                : HomeRedesignFormatting.groupedInteger(Int(value.rounded()))
        case .played, .first:
            return HomeRedesignFormatting.groupedInteger(Int(value.rounded()))
        }
    }
}

// MARK: - 2/3. Rows

/// Common shape of the eight `*LeaderboardEntry` models so one mapping serves all of them.
protocol GlobalLeaderboardEntry: Decodable {
    static var kind: GlobalLeaderboardKind { get }
    static var isMaimai: Bool { get }
    var uid: Int { get }
    var username: String { get }
    var nickname: String { get }
    var boardValue: Double { get }
}

extension MaimaiRatingLeaderboardEntry: GlobalLeaderboardEntry {
    static var kind: GlobalLeaderboardKind { .rating }
    static var isMaimai: Bool { true }
    var boardValue: Double { Double(rating) }
}

extension MaimaiTotalScoreLeaderboardEntry: GlobalLeaderboardEntry {
    static var kind: GlobalLeaderboardKind { .total }
    static var isMaimai: Bool { true }
    var boardValue: Double { totalAchievements }
}

extension MaimaiTotalPlayedLeaderboardEntry: GlobalLeaderboardEntry {
    static var kind: GlobalLeaderboardKind { .played }
    static var isMaimai: Bool { true }
    var boardValue: Double { Double(totalPlayed) }
}

extension MaimaiFirstLeaderboardEntry: GlobalLeaderboardEntry {
    static var kind: GlobalLeaderboardKind { .first }
    static var isMaimai: Bool { true }
    var boardValue: Double { Double(firstCount) }
}

extension ChunithmRatingLeaderboardEntry: GlobalLeaderboardEntry {
    static var kind: GlobalLeaderboardKind { .rating }
    static var isMaimai: Bool { false }
    var boardValue: Double { rating }
}

extension ChunithmTotalScoreLeaderboardEntry: GlobalLeaderboardEntry {
    static var kind: GlobalLeaderboardKind { .total }
    static var isMaimai: Bool { false }
    var boardValue: Double { Double(totalScore) }
}

extension ChunithmTotalPlayedLeaderboardEntry: GlobalLeaderboardEntry {
    static var kind: GlobalLeaderboardKind { .played }
    static var isMaimai: Bool { false }
    var boardValue: Double { Double(totalPlayed) }
}

extension ChunithmFirstLeaderboardEntry: GlobalLeaderboardEntry {
    static var kind: GlobalLeaderboardKind { .first }
    static var isMaimai: Bool { false }
    var boardValue: Double { Double(firstCount) }
}

struct GlobalLeaderboardRow: Identifiable, Equatable, Sendable {
    var id: Int { uid }
    let uid: Int
    let displayName: String
    let value: Double
    let valueText: String
    var rank: Int

    init(uid: Int, displayName: String, value: Double, valueText: String, rank: Int) {
        self.uid = uid
        self.displayName = displayName
        self.value = value
        self.valueText = valueText
        self.rank = rank
    }

    /// `rank` stays 0 until `assigningRanks(to:)` runs over the whole loaded list.
    init<Entry: GlobalLeaderboardEntry>(entry: Entry) {
        self.init(
            uid: entry.uid,
            displayName: Self.displayName(nickname: entry.nickname, username: entry.username, uid: entry.uid),
            value: entry.boardValue,
            valueText: Entry.kind.formatted(entry.boardValue, isMaimai: Entry.isMaimai),
            rank: 0
        )
    }

    static func displayName(nickname: String, username: String, uid: Int) -> String {
        if !nickname.isEmpty { return nickname.transformingHalfwidthFullwidth() }
        if !username.isEmpty { return username.transformingHalfwidthFullwidth() }
        return "玩家 \(uid)"
    }

    /// Standard competition ranking (1, 2, 2, 4) over every row loaded so far.
    static func assigningRanks(to rows: [GlobalLeaderboardRow]) -> [GlobalLeaderboardRow] {
        let ranks = SongStatsSummary.competitionRanks(scores: rows.map(\.value))
        return zip(rows, ranks).map { row, rank in
            var copy = row
            copy.rank = rank
            return copy
        }
    }
}

// MARK: - 4. Paging

enum GlobalLeaderboardPaging {
    static let pageSize = 100

    static func nextRange(loadedCount: Int) -> ClosedRange<Int> {
        loadedCount...(loadedCount + pageSize - 1)
    }

    /// A short page means the end of the board has been reached.
    static func canLoadMore(lastPageCount: Int) -> Bool {
        lastPageCount >= pageSize
    }

    /// Appends a page, dropping uids that already appeared (the board can shift between requests).
    static func merge(existing: [GlobalLeaderboardRow], page: [GlobalLeaderboardRow]) -> [GlobalLeaderboardRow] {
        var seen = Set(existing.map(\.uid))
        var merged = existing
        for row in page where seen.insert(row.uid).inserted {
            merged.append(row)
        }
        return GlobalLeaderboardRow.assigningRanks(to: merged)
    }
}

// MARK: - 5. Server rank

/// Common shape of the "my rank" structs returned by `/api/user/leaderboard/{game}/{type}`.
protocol GlobalLeaderboardRankSource {
    var rank: Int { get }
    var boardValue: Double { get }
}

extension MaimaiRatingRank: GlobalLeaderboardRankSource { var boardValue: Double { Double(rating) } }
extension MaimaiTotalScoreRank: GlobalLeaderboardRankSource { var boardValue: Double { totalAchievements } }
extension MaimaiTotalPlayedRank: GlobalLeaderboardRankSource { var boardValue: Double { Double(totalPlayed) } }
extension MaimaiFirstRank: GlobalLeaderboardRankSource { var boardValue: Double { Double(firstCount) } }
extension ChunithmRatingRank: GlobalLeaderboardRankSource { var boardValue: Double { rating } }
extension ChunithmTotalScoreRank: GlobalLeaderboardRankSource { var boardValue: Double { Double(totalScore) } }
extension ChunithmTotalPlayedRank: GlobalLeaderboardRankSource { var boardValue: Double { Double(totalPlayed) } }
extension ChunithmFirstRank: GlobalLeaderboardRankSource { var boardValue: Double { Double(firstCount) } }

/// The server's `rank` is a Redis `ZREVRANK`, so the first place is 0. A missing rank decodes to all zeros.
struct GlobalLeaderboardServerRank: Equatable, Sendable {
    let rank: Int
    let value: Double

    init(rank: Int, value: Double) {
        self.rank = rank
        self.value = value
    }

    init(source: some GlobalLeaderboardRankSource) {
        self.init(rank: source.rank, value: source.boardValue)
    }

    var hasEntry: Bool { rank > 0 || value > 0 }
    var displayRank: Int { rank + 1 }
}

// MARK: - 6. Pinned "my rank" bar

enum GlobalLeaderboardSelfBarState: Equatable, Sendable {
    case onBoard(rank: Int, value: Double, rowID: Int)
    case offBoard(rank: Int, value: Double, loadedCount: Int)
    case unranked(kind: GlobalLeaderboardKind)

    static func resolve(
        rows: [GlobalLeaderboardRow],
        userId: Int,
        server: GlobalLeaderboardServerRank,
        kind: GlobalLeaderboardKind
    ) -> GlobalLeaderboardSelfBarState {
        if userId != 0, let row = rows.first(where: { $0.uid == userId }) {
            return .onBoard(rank: row.rank, value: row.value, rowID: row.uid)
        }
        if server.hasEntry {
            return .offBoard(rank: server.displayRank, value: server.value, loadedCount: rows.count)
        }
        return .unranked(kind: kind)
    }

    var title: String? {
        switch self {
        case .unranked(let kind): return kind == .first ? "暂无榜一" : "暂无排名"
        case .onBoard, .offBoard: return nil
        }
    }

    var subtitle: String? {
        switch self {
        case .onBoard(let rank, _, _): return rank == 1 ? "当前第一" : nil
        case .offBoard(_, _, let loadedCount): return "未进入前 \(loadedCount) 名"
        case .unranked(let kind):
            return kind == .first ? "在任一单曲排行榜拿到第一后计入" : "完成一次传分后自动加入排行榜"
        }
    }

    var isTappable: Bool {
        if case .onBoard = self { return true }
        return false
    }

    var showsUploadButton: Bool {
        if case .unranked(let kind) = self { return kind != .first }
        return false
    }
}

// MARK: - 7. Search

struct GlobalLeaderboardSearchMatch: Equatable {
    let row: GlobalLeaderboardRow
    /// Range inside `row.displayName`; `nil` when no query is active.
    let range: Range<String.Index>?
}

enum GlobalLeaderboardSearch {
    static func filter(rows: [GlobalLeaderboardRow], query: String) -> [GlobalLeaderboardSearchMatch] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return rows.map { GlobalLeaderboardSearchMatch(row: $0, range: nil) }
        }
        return rows.compactMap { row in
            guard let range = row.displayName.range(of: trimmed, options: .caseInsensitive) else { return nil }
            return GlobalLeaderboardSearchMatch(row: row, range: range)
        }
    }
}

// MARK: - 8. Card content

enum GlobalLeaderboardCardContent: Equatable, Sendable {
    case list
    case emptyBoard
    case noSearchResult

    /// An empty board wins over any query; a search miss only applies when rows exist.
    static func resolve(rows: [GlobalLeaderboardRow], query: String) -> GlobalLeaderboardCardContent {
        guard !rows.isEmpty else { return .emptyBoard }
        return GlobalLeaderboardSearch.filter(rows: rows, query: query).isEmpty ? .noSearchResult : .list
    }
}
