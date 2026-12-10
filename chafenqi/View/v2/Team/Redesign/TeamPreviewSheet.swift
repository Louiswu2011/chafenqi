//
//  TeamPreviewSheet.swift
//  chafenqi
//
//  Team preview with an optional application message. Shared by the lobby (T2) and the
//  leaderboard (T14); `canApply == false` makes it read-only.
//

import SwiftUI
import AlertToast

struct TeamPreviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    let info: TeamBasicInfo
    let user: CFQNUser
    var canApply = true
    /// Called after a successful application, before the sheet closes.
    var onApplied: (() -> Void)?

    @State private var message = ""
    @State private var isSending = false
    @State private var errorText: String?
    @State private var sendCount = 0

    private let tracker = TeamApplicationTracker.shared

    private var theme: SongGameTheme { SongGameTheme(currentMode: user.currentMode) }
    private var applied: Bool { tracker.hasApplied(account: user.teamAccountID, game: user.currentMode, teamId: info.id) }
    private var messageState: TeamFormValidation.Text { TeamFormValidation.applyMessage(message) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    hero
                    TeamSectionTitle(text: "团队介绍").padding(.top, 10)
                    TeamGroupedCard {
                        Text(info.remarks.isEmpty ? "这个团队还没有写介绍。" : info.remarks)
                            .font(.callout)
                            .foregroundStyle(info.remarks.isEmpty ? .secondary : .primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(16)
                        TeamRowDivider()
                        HStack {
                            Text("最近活跃").foregroundStyle(.secondary)
                            Spacer()
                            Text(TeamActiveText.relative(lastActivityAt: info.lastActivityAt, now: .now) ?? "暂无")
                        }
                        .font(.subheadline)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                    }
                    if canApply && !applied {
                        TeamSectionTitle(text: "附言（选填）")
                        TeamGroupedCard {
                            ZStack(alignment: .topLeading) {
                                if message.isEmpty {
                                    Text("向队长介绍一下自己，例如常去的机厅、Rating、活跃时间")
                                        .foregroundStyle(.tertiary)
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 8)
                                        .allowsHitTesting(false)
                                        .accessibilityHidden(true)
                                }
                                TextEditor(text: $message)
                                    .scrollContentBackground(.hidden)
                                    .frame(minHeight: 84)
                                    .accessibilityLabel("附言")
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 4)
                        }
                        HStack {
                            Spacer()
                            TeamCharCounter(count: message.count, limit: TeamFormValidation.applyMessageLimit)
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 6)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color(.systemGroupedBackground))
            .safeAreaInset(edge: .bottom) {
                if canApply { footer }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭", systemImage: "xmark") { dismiss() }
                        .labelStyle(.iconOnly)
                        .buttonBorderShape(.circle)
                        .buttonStyle(.bordered)
                        .tint(.secondary)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .sensoryFeedback(.success, trigger: sendCount)
    }

    private var hero: some View {
        VStack(spacing: 0) {
            TeamGlyphBadge(theme: theme)
            Text(info.displayName)
                .font(.title2.weight(.bold))
                .multilineTextAlignment(.center)
                .padding(.top, 14)
            HStack(spacing: 6) {
                if !info.style.isEmpty {
                    TeamChip(text: info.style, tone: .tint(theme))
                }
                TeamChip(text: "本月 \(info.currentActivityPoints) 积分")
            }
            .padding(.top, 8)
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 16)
        .accessibilityElement(children: .combine)
    }

    private var footer: some View {
        VStack(spacing: 9) {
            if let errorText {
                Text(errorText)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            }
            Button(action: apply) {
                if applied {
                    Label("已发送申请", systemImage: "checkmark")
                } else if isSending {
                    ProgressView()
                } else {
                    Text("申请加入")
                }
            }
            .buttonStyle(TeamPrimaryButtonStyle(theme: theme))
            .disabled(applied || isSending || !messageState.canSubmit)
            .teamDebugID("team.apply")
            Text("队长通过后，你会自动成为成员")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(.bar)
    }

    private func apply() {
        guard !isSending, !applied, messageState.canSubmit else { return }
        isSending = true
        errorText = nil
        let token = user.jwtToken
        let submitter = user.teamAccountID
        let game = user.currentMode
        let teamId = info.id
        let text = message
        Task {
            let outcome = await CFQTeamServer.applyForTeam(
                authToken: token, game: game, teamId: teamId, message: text)
            // The account changed while the request was in flight: the result belongs to nobody on screen.
            guard submitter == user.teamAccountID else { return }
            isSending = false
            switch outcome {
            case .applied:
                tracker.recordApplied(submittedBy: submitter, current: user.teamAccountID, game: game, teamId: teamId)
                sendCount += 1
                AlertToastModel.shared.toast = AlertToast(
                    displayMode: .hud, type: .complete(.green), title: "已发送申请",
                    subTitle: "等待「\(info.displayName)」队长处理")
                onApplied?()
                dismiss()
            case .failure(let reason):
                errorText = reason
            }
        }
    }
}
