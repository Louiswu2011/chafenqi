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

    /// Only data that belongs to the current game counts.
    private var isJoined: Bool {
        team.hasData(forMode: user.currentMode)
            && team.currentTeamId != nil && !team.current.info.displayName.isEmpty
    }

    private var hasData: Bool { team.hasData(forMode: user.currentMode) }

    private var route: TeamLandingRoute {
        TeamLandingRoute.resolve(
            isLoading: team.isLoading, loadFailed: team.loadFailed,
            isJoined: isJoined, hasData: hasData)
    }

    /// Joined view shows its own failure notice here; the lobby reports list failure inside the list.
    private var showsRefreshNotice: Bool {
        route == .joined && TeamLandingRoute.showsRefreshFailure(
            isLoading: team.isLoading, loadFailed: team.teamLoadFailed, hasData: hasData)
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
        .safeAreaInset(edge: .top, spacing: 0) {
            if showsRefreshNotice {
                HStack(spacing: 8) {
                    Label("团队数据刷新失败，显示的是上次内容", systemImage: "exclamationmark.triangle")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 8)
                    Button("重试") { team.refresh(user: user) }
                        .font(.footnote.weight(.semibold))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(.bar)
            }
        }
        .task {
            team.refresh(user: user)
        }
    }
}
