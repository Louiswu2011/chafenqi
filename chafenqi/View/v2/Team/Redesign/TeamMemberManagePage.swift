//
//  TeamMemberManagePage.swift
//  chafenqi
//
//  T12 member management: swipe actions (transfer leader / remove), three sort orders;
//  the leader row has no actions.
//

import SwiftUI

struct TeamMemberManagePage: View {
    @Environment(\.colorScheme) private var colorScheme

    @ObservedObject var team: CFQTeam
    @ObservedObject var user: CFQNUser
    /// Pops every management page (used after leadership was transferred).
    let popToHome: () -> Void

    @State private var sort: TeamManageSort = .joinDate
    @State private var transferTarget: TeamMember?
    @State private var kickTarget: TeamMember?
    @State private var showTransferConfirm = false
    @State private var showKickConfirm = false

    private var info: TeamBasicInfo { team.current.info }
    private var theme: SongGameTheme { SongGameTheme(currentMode: user.currentMode) }

    var body: some View {
        let members = sort.sorted(team.current.members, leaderUserId: info.leaderUserId)
        List {
            Section {
                ForEach(members) { member in
                    row(member)
                }
            } header: {
                HStack {
                    Text("\(members.count) 名成员").monospacedDigit()
                    Spacer()
                    Menu {
                        Picker("排序方式", selection: $sort) {
                            ForEach(TeamManageSort.allCases) { Text($0.title).tag($0) }
                        }
                    } label: {
                        Label("按\(sort.title)", systemImage: "chevron.up.chevron.down")
                            .labelStyle(.titleAndIcon)
                            .font(.footnote.weight(.medium))
                    }
                }
                .textCase(nil)
            } footer: {
                Text("向左轻扫成员可转让队长或移出团队。")
            }
        }
        .settingsListStyle()
        .navigationTitle("成员管理")
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.selection, trigger: sort)
        .alert("把队长转让给 \(transferTarget?.nickname.transformingHalfwidthFullwidth() ?? "")？",
               isPresented: $showTransferConfirm, presenting: transferTarget) { member in
            Button("取消", role: .cancel) {}
            Button("转让", role: .destructive) { transfer(member) }
        } message: { _ in
            Text("转让后你将成为普通成员，无法再管理团队。")
        }
        .alert("将 \(kickTarget?.nickname.transformingHalfwidthFullwidth() ?? "") 移出团队？",
               isPresented: $showKickConfirm, presenting: kickTarget) { member in
            Button("取消", role: .cancel) {}
            Button("移出", role: .destructive) { kick(member) }
        } message: { _ in
            Text("对方的本月贡献积分会保留在团队中。之后可以重新申请加入。")
        }
    }

    @ViewBuilder
    private func row(_ member: TeamMember) -> some View {
        let isLeader = member.userId == info.leaderUserId
        HStack(spacing: 12) {
            TeamAvatarView(member: member, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(member.nickname.transformingHalfwidthFullwidth())
                        .font(.callout.weight(.semibold))
                        .lineLimit(1)
                    if isLeader { TeamRoleTag(kind: .leader, theme: theme) }
                    if member.userId == user.userId { TeamRoleTag(kind: .me, theme: theme) }
                }
                Text(sort.subtitle(for: member, now: .now))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(minHeight: 52)
        .accessibilityElement(children: .combine)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if !isLeader {
                Button("移出", systemImage: "person.fill.xmark", role: .destructive) {
                    kickTarget = member
                    showKickConfirm = true
                }
                Button("转让队长", systemImage: "arrow.left.arrow.right") {
                    transferTarget = member
                    showTransferConfirm = true
                }
                .tint(theme.primaryColor(for: colorScheme))
            }
        }
    }

    private func transfer(_ member: TeamMember) {
        let token = user.jwtToken, game = user.currentMode, teamId = info.id
        Task {
            let result = await CFQTeamServer.adminTransferOwnership(
                authToken: token, game: game, teamId: teamId, newLeaderUserId: member.userId)
            if result.isEmpty {
                TeamToast.success("\(member.nickname.transformingHalfwidthFullwidth()) 已成为队长")
                popToHome()
                team.refresh(user: user)
            } else {
                TeamToast.failure("转让失败", result)
            }
        }
    }

    private func kick(_ member: TeamMember) {
        let token = user.jwtToken, game = user.currentMode, teamId = info.id
        Task {
            let result = await CFQTeamServer.adminKickMember(
                authToken: token, game: game, teamId: teamId, memberId: member.userId)
            if result.isEmpty {
                TeamToast.success("已将 \(member.nickname.transformingHalfwidthFullwidth()) 移出团队")
                team.refresh(user: user)
            } else {
                TeamToast.failure("移出失败", result)
            }
        }
    }
}
