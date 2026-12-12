//
//  GlobalLeaderboardModel.swift
//  chafenqi
//
//  Per-segment board state and paging for the national leaderboard page.
//

import Foundation
import Observation

enum GlobalLeaderboardBoardState: Equatable {
    case idle
    case loading
    case ready(rows: [GlobalLeaderboardRow], canLoadMore: Bool, isLoadingMore: Bool)
    case failed(message: String)

    var rows: [GlobalLeaderboardRow] {
        if case .ready(let rows, _, _) = self { return rows }
        return []
    }
}

enum GlobalLeaderboardFailure {
    static func message(for error: Error) -> String {
        if let urlError = error as? URLError {
            switch urlError.code {
            case .timedOut: return "网络请求超时"
            case .notConnectedToInternet, .networkConnectionLost: return "网络连接不可用"
            default: break
            }
        }
        let description = error.localizedDescription
        return description.isEmpty ? "未知错误" : description
    }
}

@MainActor
@Observable
final class GlobalLeaderboardModel {
    typealias PageFetcher = @MainActor (GlobalLeaderboardKind, ClosedRange<Int>) async throws -> [GlobalLeaderboardRow]

    /// Set once the first "my rank" refresh has finished, so the bar does not flash "暂无排名".
    var ranksLoaded = false
    private(set) var boards: [GlobalLeaderboardKind: GlobalLeaderboardBoardState] = [:]

    @ObservationIgnored private let fetchPage: PageFetcher

    init(fetchPage: @escaping PageFetcher) {
        self.fetchPage = fetchPage
    }

    func state(for kind: GlobalLeaderboardKind) -> GlobalLeaderboardBoardState {
        boards[kind] ?? .idle
    }

    /// Loads the first page unless the board already has content. `force` re-fetches
    /// (retry / pull to refresh); a forced refresh keeps existing rows visible if it fails.
    func loadFirstPage(_ kind: GlobalLeaderboardKind, force: Bool = false) async {
        switch state(for: kind) {
        case .ready where !force, .loading:
            return
        default:
            break
        }
        let hadRows = !state(for: kind).rows.isEmpty
        if !(force && hadRows) {
            boards[kind] = .loading
        }
        do {
            let page = try await fetchPage(kind, GlobalLeaderboardPaging.nextRange(loadedCount: 0))
            try Task.checkCancellation()
            boards[kind] = Self.readyState(rows: GlobalLeaderboardPaging.merge(existing: [], page: page), lastPageCount: page.count)
        } catch {
            if Task.isCancelled {
                if state(for: kind) == .loading { boards[kind] = .idle }
            } else if !(force && hadRows) {
                boards[kind] = .failed(message: GlobalLeaderboardFailure.message(for: error))
            }
        }
    }

    func loadMore(_ kind: GlobalLeaderboardKind) async {
        guard case .ready(let rows, true, false) = state(for: kind) else { return }
        boards[kind] = .ready(rows: rows, canLoadMore: true, isLoadingMore: true)
        do {
            let page = try await fetchPage(kind, GlobalLeaderboardPaging.nextRange(loadedCount: rows.count))
            try Task.checkCancellation()
            boards[kind] = Self.readyState(
                rows: GlobalLeaderboardPaging.merge(existing: rows, page: page),
                lastPageCount: page.count
            )
        } catch {
            // Keep what is already loaded; the button becomes available again for another try.
            boards[kind] = .ready(rows: rows, canLoadMore: true, isLoadingMore: false)
        }
    }

    /// Warms the other segments' first pages. Failures are ignored and the board stays idle
    /// so selecting it later triggers a normal load.
    func prefetch(except current: GlobalLeaderboardKind) async {
        for kind in GlobalLeaderboardKind.allCases where kind != current {
            guard !Task.isCancelled else { return }
            guard state(for: kind) == .idle else { continue }
            guard let page = try? await fetchPage(kind, GlobalLeaderboardPaging.nextRange(loadedCount: 0)),
                  !Task.isCancelled,
                  state(for: kind) == .idle else { continue }
            boards[kind] = Self.readyState(rows: GlobalLeaderboardPaging.merge(existing: [], page: page), lastPageCount: page.count)
        }
    }

    private static func readyState(rows: [GlobalLeaderboardRow], lastPageCount: Int) -> GlobalLeaderboardBoardState {
        .ready(rows: rows, canLoadMore: GlobalLeaderboardPaging.canLoadMore(lastPageCount: lastPageCount), isLoadingMore: false)
    }
}

// MARK: - Live fetching

extension GlobalLeaderboardModel {
    /// Production fetcher: reads the token when called and maps (game, segment) to the entry type.
    static func liveFetcher(user: CFQNUser, isMaimai: Bool) -> PageFetcher {
        { kind, range in
            let game: CFQServer.GameType = isMaimai ? .Maimai : .Chunithm
            let token = user.jwtToken
            func rows<Entry: GlobalLeaderboardEntry>(_ type: [Entry].Type) async throws -> [GlobalLeaderboardRow] {
                let entries = try await CFQStatsServer.fetchTotalLeaderboardPage(
                    authToken: token, game: game, type: type, start: range.lowerBound, stop: range.upperBound
                )
                return entries.map { GlobalLeaderboardRow(entry: $0) }
            }
            switch (isMaimai, kind) {
            case (true, .rating): return try await rows(MaimaiRatingLeaderboard.self)
            case (true, .total): return try await rows(MaimaiTotalScoreLeaderboard.self)
            case (true, .played): return try await rows(MaimaiTotalPlayedLeaderboard.self)
            case (true, .first): return try await rows(MaimaiFirstLeaderboard.self)
            case (false, .rating): return try await rows(ChunithmRatingLeaderboard.self)
            case (false, .total): return try await rows(ChunithmTotalScoreLeaderboard.self)
            case (false, .played): return try await rows(ChunithmTotalPlayedLeaderboard.self)
            case (false, .first): return try await rows(ChunithmFirstLeaderboard.self)
            }
        }
    }
}

extension GlobalLeaderboardServerRank {
    /// The user's cached server rank for a segment of the current game.
    @MainActor
    static func current(for kind: GlobalLeaderboardKind, user: CFQNUser, isMaimai: Bool) -> GlobalLeaderboardServerRank {
        if isMaimai {
            let custom = user.maimai.custom
            switch kind {
            case .rating: return GlobalLeaderboardServerRank(source: custom.ratingRank)
            case .total: return GlobalLeaderboardServerRank(source: custom.totalScoreRank)
            case .played: return GlobalLeaderboardServerRank(source: custom.totalPlayedRank)
            case .first: return GlobalLeaderboardServerRank(source: custom.firstRank)
            }
        } else {
            let custom = user.chunithm.custom
            switch kind {
            case .rating: return GlobalLeaderboardServerRank(source: custom.ratingRank)
            case .total: return GlobalLeaderboardServerRank(source: custom.totalScoreRank)
            case .played: return GlobalLeaderboardServerRank(source: custom.totalPlayedRank)
            case .first: return GlobalLeaderboardServerRank(source: custom.firstRank)
            }
        }
    }
}
