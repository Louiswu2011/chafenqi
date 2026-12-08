//
//  TeamPostSheet.swift
//  chafenqi
//
//  Write-a-post sheet for the bulletin board (T9). Owns its actions and dismisses itself.
//

import SwiftUI
import AlertToast

struct TeamPostSheet: View {
    @Environment(\.dismiss) private var dismiss

    @ObservedObject var team: CFQTeam
    @ObservedObject var user: CFQNUser

    @State private var text = ""
    @State private var isSending = false
    @State private var errorText: String?
    @FocusState private var focused: Bool

    private var state: TeamFormValidation.Text { TeamFormValidation.bulletin(text) }
    private var me: TeamMember? { team.current.members.first { $0.userId == user.userId } }
    private var myName: String { me?.nickname.transformingHalfwidthFullwidth() ?? user.username }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        if let me {
                            TeamAvatarView(member: me, size: 32)
                        } else {
                            TeamAvatarView(urlString: "", nickname: myName, userId: user.userId, size: 32)
                        }
                        Text("以 \(Text(myName).fontWeight(.semibold).foregroundStyle(Color.primary)) 的身份发布")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    TeamGroupedCard {
                        VStack(alignment: .trailing, spacing: 0) {
                            TextEditor(text: $text)
                                .scrollContentBackground(.hidden)
                                .frame(minHeight: 200)
                                .focused($focused)
                                .overlay(alignment: .topLeading) {
                                    if text.isEmpty {
                                        Text("写点什么，全队成员都能看到")
                                            .foregroundStyle(.tertiary)
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 8)
                                            .allowsHitTesting(false)
                                            .accessibilityHidden(true)
                                    }
                                }
                                .accessibilityLabel("留言内容")
                            TeamCharCounter(count: state.count, limit: TeamFormValidation.bulletinLimit)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                    }
                    if let errorText {
                        Text(errorText).font(.footnote).foregroundStyle(.red)
                    }
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("写留言")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("发布", action: submit)
                        .fontWeight(.semibold)
                        .disabled(!state.canSubmit || isSending)
                        .teamDebugID("team.postSubmit")
                }
            }
            .task { focused = true }
        }
        .presentationDetents([.large])
        .interactiveDismissDisabled(!text.isEmpty || isSending)
    }

    private func submit() {
        guard state.canSubmit, !isSending else { return }
        isSending = true
        errorText = nil
        let token = user.jwtToken, game = user.currentMode, teamId = team.current.info.id
        let message = text.teamTrimmed
        Task {
            let result = await CFQTeamServer.addTeamBulletinBoardEntry(
                authToken: token, game: game, teamId: teamId, message: message)
            isSending = false
            if result.isEmpty {
                AlertToastModel.shared.toast = AlertToast(displayMode: .hud, type: .complete(.green), title: "发布成功")
                team.refresh(user: user)
                dismiss()
            } else {
                errorText = result
            }
        }
    }
}
