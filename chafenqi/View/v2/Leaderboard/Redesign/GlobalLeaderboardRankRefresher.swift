//
//  GlobalLeaderboardRankRefresher.swift
//  chafenqi
//
//  Fetches the current user's four national ranks and writes them back to the user model.
//  Shared by the home card (H7) and the leaderboard page (L1).
//

import Foundation

@MainActor
enum GlobalLeaderboardRankRefresher {
    /// Writes back only if the task was not cancelled and the session and game mode are unchanged.
    static func refresh(user: CFQNUser) async {
        guard user.didLogin, user.isPremium, !user.jwtToken.isEmpty else { return }

        let mode = user.currentMode
        let token = user.jwtToken
        let session = user.sessionID

        if mode == 1 {
            async let ratingTask = CFQUserServer.fetchLeaderboardRank(authToken: token, type: MaimaiRatingRank.self)
            async let scoreTask = CFQUserServer.fetchLeaderboardRank(authToken: token, type: MaimaiTotalScoreRank.self)
            async let playedTask = CFQUserServer.fetchLeaderboardRank(authToken: token, type: MaimaiTotalPlayedRank.self)
            async let firstTask = CFQUserServer.fetchLeaderboardRank(authToken: token, type: MaimaiFirstRank.self)

            let (rating, score, played, first) = await (ratingTask, scoreTask, playedTask, firstTask)
            guard !Task.isCancelled, user.sessionID == session, user.currentMode == mode else { return }

            if let rating { user.maimai.custom.ratingRank = rating }
            if let score { user.maimai.custom.totalScoreRank = score }
            if let played { user.maimai.custom.totalPlayedRank = played }
            if let first { user.maimai.custom.firstRank = first }
        } else {
            async let ratingTask = CFQUserServer.fetchLeaderboardRank(authToken: token, type: ChunithmRatingRank.self)
            async let scoreTask = CFQUserServer.fetchLeaderboardRank(authToken: token, type: ChunithmTotalScoreRank.self)
            async let playedTask = CFQUserServer.fetchLeaderboardRank(authToken: token, type: ChunithmTotalPlayedRank.self)
            async let firstTask = CFQUserServer.fetchLeaderboardRank(authToken: token, type: ChunithmFirstRank.self)

            let (rating, score, played, first) = await (ratingTask, scoreTask, playedTask, firstTask)
            guard !Task.isCancelled, user.sessionID == session, user.currentMode == mode else { return }

            if let rating { user.chunithm.custom.ratingRank = rating }
            if let score { user.chunithm.custom.totalScoreRank = score }
            if let played { user.chunithm.custom.totalPlayedRank = played }
            if let first { user.chunithm.custom.firstRank = first }
        }
    }
}
