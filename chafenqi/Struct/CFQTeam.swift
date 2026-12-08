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
    /// True when the last refresh failed; already shown data is kept.
    @Published var loadFailed: Bool = false
    
    @Published var currentTeamId: Int? = nil
    @Published var current: TeamInfo = TeamInfo.empty
    
    @Published var list: [TeamBasicInfo] = []
    @Published var sortedList: [TeamBasicInfo] = []
    
    private let fetcher: CFQTeamFetching
    private var refreshTask: Task<Void, Never>?
    
    init(fetcher: CFQTeamFetching = LiveCFQTeamFetcher()) {
        self.fetcher = fetcher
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
        isLoading = true
        loadFailed = false
        let fetcher = self.fetcher
        let task = Task {
            do {
                let currentTeamId = try await fetcher.loadCurrentTeam(token: token, mode: mode)
                try Task.checkCancellation()
                let allTeams = try await fetcher.loadAllTeams(token: token, mode: mode)
                try Task.checkCancellation()
                var currentTeam: TeamInfo?
                if let currentTeamId = currentTeamId {
                    do {
                        currentTeam = try await fetcher.loadTeamInfo(token: token, mode: mode, teamId: currentTeamId)
                    } catch TeamServerError.badStatus(404) {
                        // The team was dissolved or the user was removed: treat as not joined.
                        currentTeam = nil
                    }
                    try Task.checkCancellation()
                }

                if let currentTeamId = currentTeamId, let currentTeam = currentTeam {
                    self.currentTeamId = currentTeamId
                    self.current = currentTeam
                } else {
                    self.currentTeamId = nil
                    self.current = TeamInfo.empty
                }
                self.list = allTeams
                self.sortedList = allTeams.sorted { $0.currentActivityPoints > $1.currentActivityPoints }
                self.isLoading = false
            } catch is CancellationError {
                return
            } catch {
                if Task.isCancelled { return }
                self.loadFailed = true
                self.isLoading = false
            }
        }
        refreshTask = task
        return task
    }
}
