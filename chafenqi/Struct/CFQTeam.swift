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
}

@MainActor
class CFQTeam: ObservableObject {
    @Published var isLoading: Bool = false
    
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
        let fetcher = self.fetcher
        let task = Task {
            let currentTeamId = await fetcher.fetchCurrentTeam(token: token, mode: mode)
            if Task.isCancelled { return }
            let allTeams = await fetcher.fetchAllTeams(token: token, mode: mode)
            if Task.isCancelled { return }
            var currentTeam: TeamInfo?
            if let currentTeamId = currentTeamId {
                currentTeam = await fetcher.fetchTeamInfo(token: token, mode: mode, teamId: currentTeamId)
                if Task.isCancelled { return }
            }

            if currentTeamId != nil {
                if let currentTeam = currentTeam {
                    self.currentTeamId = currentTeamId
                    self.current = currentTeam
                }
            } else {
                self.current = TeamInfo.empty
            }
            self.list = allTeams
            self.sortedList = allTeams.sorted { $0.currentActivityPoints > $1.currentActivityPoints }
            self.isLoading = false
        }
        refreshTask = task
        return task
    }
}
