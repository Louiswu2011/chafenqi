//
//  CFQTeam.swift
//  chafenqi
//
//  Created by 刘易斯 on 2024/12/25.
//

import Foundation

/// The server calls `CFQTeam` needs. Injectable so refresh ordering can be tested.
protocol CFQTeamFetching {
    func fetchCurrentTeam(token: String, mode: Int) async -> Int?
    func fetchTeamInfo(token: String, mode: Int, teamId: Int) async -> TeamInfo?
    func fetchAllTeams(token: String, mode: Int) async -> [TeamBasicInfo]

    /// Throwing variants used by `CFQTeam.refresh` so failures can be told apart from "no team".
    func loadCurrentTeam(token: String, mode: Int) async throws -> Int?
    func loadTeamInfo(token: String, mode: Int, teamId: Int) async throws -> TeamInfo
    func loadAllTeams(token: String, mode: Int) async throws -> [TeamBasicInfo]
}

extension CFQTeamFetching {
    func loadCurrentTeam(token: String, mode: Int) async throws -> Int? {
        await fetchCurrentTeam(token: token, mode: mode)
    }

    func loadTeamInfo(token: String, mode: Int, teamId: Int) async throws -> TeamInfo {
        guard let info = await fetchTeamInfo(token: token, mode: mode, teamId: teamId) else {
            throw TeamServerError.badStatus(0)
        }
        return info
    }

    func loadAllTeams(token: String, mode: Int) async throws -> [TeamBasicInfo] {
        await fetchAllTeams(token: token, mode: mode)
    }
}

struct LiveCFQTeamFetcher: CFQTeamFetching {
    func fetchCurrentTeam(token: String, mode: Int) async -> Int? {
        await CFQTeamServer.fetchCurrentTeam(authToken: token, game: mode)
    }

    func fetchTeamInfo(token: String, mode: Int, teamId: Int) async -> TeamInfo? {
        await CFQTeamServer.fetchTeamInfo(authToken: token, game: mode, teamId: teamId)
    }

    func fetchAllTeams(token: String, mode: Int) async -> [TeamBasicInfo] {
        await CFQTeamServer.fetchAllTeamInfos(authToken: token, game: mode)
    }

    func loadCurrentTeam(token: String, mode: Int) async throws -> Int? {
        try await CFQTeamServer.loadCurrentTeam(authToken: token, game: mode)
    }

    func loadTeamInfo(token: String, mode: Int, teamId: Int) async throws -> TeamInfo {
        try await CFQTeamServer.loadTeamInfo(authToken: token, game: mode, teamId: teamId)
    }

    func loadAllTeams(token: String, mode: Int) async throws -> [TeamBasicInfo] {
        try await CFQTeamServer.loadAllTeamInfos(authToken: token, game: mode)
    }
}

@MainActor
class CFQTeam: ObservableObject {
    @Published var isLoading: Bool = false
    /// Aggregate of `teamLoadFailed` and `listLoadFailed`; already shown same-game data is kept.
    @Published var loadFailed: Bool = false
    /// Membership or team details failed to load in the last refresh.
    @Published var teamLoadFailed: Bool = false
    /// The recommended list failed to load in the last refresh.
    @Published var listLoadFailed: Bool = false
    
    @Published var currentTeamId: Int? = nil
    @Published var current: TeamInfo = TeamInfo.empty {
        didSet { currentSnapshot = TeamCurrentSnapshot(current) }
    }
    /// Course ranking and grouped activities derived from `current`; rebuilt whenever it changes.
    private(set) var currentSnapshot = TeamCurrentSnapshot()
    
    @Published var list: [TeamBasicInfo] = [] {
        didSet { listSnapshot = TeamListSnapshot(list) }
    }
    /// Rankings and the recommended list derived from `list`; rebuilt whenever it changes.
    private(set) var listSnapshot = TeamListSnapshot()
    
    /// The game the published data belongs to; nil before the first refresh.
    private(set) var loadedMode: Int?
    /// Whether membership (joined or not) was read successfully for `loadedMode`.
    private(set) var membershipResolved = false
    
    private let fetcher: CFQTeamFetching
    private var refreshTask: Task<Void, Never>?
    
    init(fetcher: CFQTeamFetching = LiveCFQTeamFetcher()) {
        self.fetcher = fetcher
    }
    
    /// Whether anything shown belongs to `mode` (data from another game never counts).
    func hasData(forMode mode: Int) -> Bool {
        guard loadedMode == mode else { return false }
        return membershipResolved || !list.isEmpty
    }
    
    /// Starts a refresh for the user's current game.
    func refresh(user: CFQNUser) {
        refresh(token: user.jwtToken, mode: user.currentMode)
    }
    
    /// The returned task can be awaited (tests do).
    @discardableResult
    func refresh(token: String, mode: Int) -> Task<Void, Never> {
        // A newer refresh supersedes the previous one: it must not write anything anymore.
        refreshTask?.cancel()
        if loadedMode != mode {
            // Another game's data must never be shown for this game, not even for a frame.
            currentTeamId = nil
            current = TeamInfo.empty
            list = []
            membershipResolved = false
            loadedMode = mode
        }
        isLoading = true
        loadFailed = false
        teamLoadFailed = false
        listLoadFailed = false
        let fetcher = self.fetcher
        let task = Task {
            async let teamResult = Self.loadMembership(fetcher: fetcher, token: token, mode: mode)
            async let listResult = Self.loadList(fetcher: fetcher, token: token, mode: mode)
            let (membership, teams) = await (teamResult, listResult)
            if Task.isCancelled { return }

            switch membership {
            case .success(let joined):
                self.membershipResolved = true
                self.currentTeamId = joined?.id
                self.current = joined?.info ?? TeamInfo.empty
            case .failure:
                // Keep same-game data; another game's was already cleared above.
                self.teamLoadFailed = true
            }
            switch teams {
            case .success(let allTeams):
                self.list = allTeams
            case .failure:
                self.listLoadFailed = true
            }
            self.loadFailed = self.teamLoadFailed || self.listLoadFailed
            self.isLoading = false
        }
        refreshTask = task
        return task
    }
    
    /// nil result = not in a team (including a dissolved team). Membership failure also fails the details.
    private nonisolated static func loadMembership(
        fetcher: CFQTeamFetching, token: String, mode: Int
    ) async -> Result<(id: Int, info: TeamInfo)?, Error> {
        do {
            guard let teamId = try await fetcher.loadCurrentTeam(token: token, mode: mode) else {
                return .success(nil)
            }
            do {
                let info = try await fetcher.loadTeamInfo(token: token, mode: mode, teamId: teamId)
                return .success((teamId, info))
            } catch TeamServerError.badStatus(404) {
                // The team was dissolved or the user was removed: treat as not joined.
                return .success(nil)
            }
        } catch {
            return .failure(error)
        }
    }
    
    private nonisolated static func loadList(
        fetcher: CFQTeamFetching, token: String, mode: Int
    ) async -> Result<[TeamBasicInfo], Error> {
        do {
            return .success(try await fetcher.loadAllTeams(token: token, mode: mode))
        } catch {
            return .failure(error)
        }
    }
}
