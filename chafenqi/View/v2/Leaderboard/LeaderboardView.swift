//
//  LeaderboardView.swift
//  chafenqi
//
//  National leaderboard entry point (G5 / L1). The page itself lives in
//  `Redesign/GlobalLeaderboardScreen.swift`; the game mode is part of the view identity so
//  switching games resets the whole page and cancels in-flight requests.
//

import SwiftUI

struct LeaderboardView: View {
    @ObservedObject var user: CFQNUser
    private let initialTab: Int
    private let onGoToUpdater: (() -> Void)?

    @Environment(\.dismiss) private var dismiss

    init(user: CFQNUser, initialTab: Int = 0, onGoToUpdater: (() -> Void)? = nil) {
        self.user = user
        self.initialTab = initialTab
        self.onGoToUpdater = onGoToUpdater
    }

    var body: some View {
        GlobalLeaderboardScreen(
            user: user,
            initialTab: initialTab,
            onGoToUpdater: onGoToUpdater.map { callback in
                {
                    dismiss()
                    callback()
                }
            }
        )
        .id(user.currentMode)
    }
}
