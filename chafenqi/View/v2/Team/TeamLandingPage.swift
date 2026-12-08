//
//  TeamLandingPage.swift
//  chafenqi
//
//  Created by 刘易斯 on 2024/12/24.
//
//  T1 landing route: skeleton while loading, retryable failure, then the team home or the lobby.
//

import SwiftUI

struct TeamLandingPage: View {
    @ObservedObject var team: CFQTeam
    @ObservedObject var user: CFQNUser

    private var isJoined: Bool {
        team.currentTeamId != nil && !team.current.info.displayName.isEmpty
    }

    private var route: TeamLandingRoute {
        TeamLandingRoute.resolve(
            isLoading: team.isLoading, loadFailed: team.loadFailed,
            isJoined: isJoined, hasData: isJoined || !team.list.isEmpty)
    }

    var body: some View {
        Group {
            switch route {
            case .loading:
                TeamLoadingSkeleton()
            case .failed:
                ContentUnavailableView {
                    Label("无法加载团队", systemImage: "wifi.exclamationmark")
                } description: {
                    Text("网络连接不稳定或服务器暂时不可用。团队数据不会丢失，请稍后重试。")
                } actions: {
                    Button("重试", systemImage: "arrow.clockwise") { team.refresh(user: user) }
                        .buttonStyle(.bordered)
                }
                .navigationTitle("团队")
                .navigationBarTitleDisplayMode(.inline)
            case .joined:
                TeamHomePage(team: team, user: user)
            case .lobby:
                TeamLobbyView(team: team, user: user)
            }
        }
        .task {
            team.refresh(user: user)
        }
    }
}
