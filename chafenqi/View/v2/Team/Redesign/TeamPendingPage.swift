//
//  TeamPendingPage.swift
//  chafenqi
//
//  T13 join requests: one card per applicant with reject / accept buttons, the free slots in the
//  section header, pull to refresh and an empty state.
//

import SwiftUI

struct TeamPendingPage: View {
    @Environment(\.colorScheme) private var colorScheme

    @ObservedObject var team: CFQTeam
    @ObservedObject var user: CFQNUser

    @State private var rejectTarget: TeamPendingMember?
    @State private var showRejectConfirm = false
    @State private var isWorking = false

    private var theme: SongGameTheme { SongGameTheme(currentMode: user.currentMode) }
    private var info: TeamBasicInfo { team.current.info }
    private var slotsLeft: Int { TeamManageLogic.slotsLeft(memberCount: team.current.members.count) }

    var body: some View {
        let pending = TeamManageLogic.pendingNewestFirst(team.current.pendingMembers)
        List {
            if !pending.isEmpty {
                Section {
                    ForEach(pending, id: \.userId) { applicant in
                        card(applicant)
                    }
                } header: {
                    HStack {
                        Text("\(pending.count) 条待处理").monospacedDigit()
                        Spacer()
                        Text(TeamManageLogic.slotsText(slotsLeft))
                            .monospacedDigit()
                            .foregroundStyle(slotsLeft > 0 ? Color.secondary : Color.red)
                    }
                    .textCase(nil)
                } footer: {
                    if slotsLeft == 0 {
                        Text("团队已满 \(TeamManageLogic.maxMembers) 人，需先移出成员才能通过新的申请。")
                    }
                }
            }
        }
        .settingsListStyle()
        .teamDebugID("team.pending")
        .overlay {
            if pending.isEmpty {
                ContentUnavailableView(
                    "没有新的加入申请", systemImage: "tray",
                    description: Text("玩家通过团队代码或推荐列表申请后，会显示在这里。"))
            }
        }
        .refreshable {
            await team.refresh(token: user.jwtToken, mode: user.currentMode).value
        }
        .navigationTitle("加入申请")
        .navigationBarTitleDisplayMode(.inline)
        .alert("拒绝 \(rejectTarget?.nickname.transformingHalfwidthFullwidth() ?? "") 的申请？",
               isPresented: $showRejectConfirm, presenting: rejectTarget) { applicant in
            Button("取消", role: .cancel) {}
            Button("拒绝", role: .destructive) { reject(applicant) }
        } message: { _ in
            Text("对方之后仍可以再次申请。")
        }
    }

    private func card(_ applicant: TeamPendingMember) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                TeamAvatarView(urlString: applicant.avatar, nickname: applicant.nickname, userId: applicant.userId, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(applicant.nickname.transformingHalfwidthFullwidth())
                        .font(.callout.weight(.semibold))
                        .lineLimit(1)
                    Text(subtitle(applicant))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 1) {
                    Text(applicant.rating).font(.headline.monospacedDigit())
                    Text(user.currentMode == 1 ? "DX Rating" : "Rating")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            if !applicant.message.teamTrimmed.isEmpty {
                Text(applicant.message.teamTrimmed)
                    .font(.subheadline)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.tertiarySystemFill), in: .rect(cornerRadius: 10, style: .continuous))
            }
            HStack(spacing: 10) {
                Button("拒绝") {
                    rejectTarget = applicant
                    showRejectConfirm = true
                }
                .buttonStyle(.bordered)
                .tint(.secondary)
                Button("通过", systemImage: "checkmark") { accept(applicant) }
                    .buttonStyle(.borderedProminent)
                    .tint(theme.primaryColor(for: colorScheme))
                    .foregroundStyle(theme.primaryButtonForegroundColor(for: colorScheme))
                    .disabled(slotsLeft == 0)
            }
            .controlSize(.large)
            .buttonBorderShape(.roundedRectangle(radius: 10))
            .frame(maxWidth: .infinity)
            .disabled(isWorking)
        }
        .padding(.vertical, 6)
        .listRowSeparator(.hidden)
    }

    private func subtitle(_ applicant: TeamPendingMember) -> String {
        let time = TeamHomeLogic.dayTimeText(
            timestamp: applicant.timestamp, now: .now, timeZone: .current)
        let trophy = applicant.trophy.teamTrimmed
        return trophy.isEmpty ? "\(time) 申请" : "\(trophy) · \(time) 申请"
    }

    private func accept(_ applicant: TeamPendingMember) {
        let token = user.jwtToken, game = user.currentMode, teamId = info.id
        isWorking = true
        Task {
            let result = await CFQTeamServer.adminAcceptMember(
                authToken: token, game: game, teamId: teamId, pendingMemberId: applicant.userId)
            isWorking = false
            switch result {
            case .success:
                TeamToast.success("已通过 \(applicant.nickname.transformingHalfwidthFullwidth()) 的申请")
                team.refresh(user: user)
            case .failure(let reason):
                TeamToast.failure("通过申请失败", reason)
            }
        }
    }

    private func reject(_ applicant: TeamPendingMember) {
        let token = user.jwtToken, game = user.currentMode, teamId = info.id
        isWorking = true
        Task {
            let result = await CFQTeamServer.adminRejectMember(
                authToken: token, game: game, teamId: teamId, pendingMemberId: applicant.userId)
            isWorking = false
            switch result {
            case .success:
                TeamToast.success("已拒绝 \(applicant.nickname.transformingHalfwidthFullwidth()) 的申请")
                team.refresh(user: user)
            case .failure(let reason):
                TeamToast.failure("拒绝申请失败", reason)
            }
        }
    }
}
