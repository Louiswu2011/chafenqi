//
//  TeamCreateSheet.swift
//  chafenqi
//
//  T3 create-team sheet: feature intro first, then the profile form.
//

import SwiftUI
import AlertToast

struct TeamCreateSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @ObservedObject var team: CFQTeam
    @ObservedObject var user: CFQNUser

    @State private var showForm = false
    @State private var showPremium = false
    @State private var name = ""
    @State private var style = ""
    @State private var remarks = ""
    @State private var promotable = true
    @State private var isSubmitting = false
    @State private var errorText: String?

    private var theme: SongGameTheme { SongGameTheme(currentMode: user.currentMode) }

    private var canSubmit: Bool {
        let profile = TeamFormValidation.profile(name: name, style: style, remarks: remarks)
        return profile.canSubmit && !style.teamTrimmed.isEmpty && !remarks.teamTrimmed.isEmpty
    }

    var body: some View {
        NavigationStack {
            intro
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("取消") { dismiss() }
                    }
                }
                .navigationDestination(isPresented: $showForm) {
                    TeamCreateForm(
                        name: $name, style: $style, remarks: $remarks, promotable: $promotable,
                        theme: theme, canSubmit: canSubmit, isSubmitting: isSubmitting,
                        errorText: errorText, onSubmit: submit)
                }
                .navigationDestination(isPresented: $showPremium) {
                    NotPremiumView(user: user)
                }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private var intro: some View {
        let features: [(String, String, String)] = [
            ("person.2.fill", "成员一览", "通过团队代码邀请好友，查看成员的 Rating、游玩次数与贡献。"),
            ("message.fill", "留言板", "约拼机、分享手元，留言对全队可见。"),
            ("chart.bar.fill", "月度排行", "成员游玩并传分为团队积分，参加每月团队排行榜。"),
            ("list.bullet.rectangle.fill", "组曲挑战", "队长挑选 3 张谱面组成组曲，成员按顺序游玩后参加队内排行。")
        ]
        return ScrollView {
            VStack(spacing: 0) {
                TeamGlyphBadge(theme: theme)
                Text("创建团队")
                    .font(.system(.largeTitle, weight: .bold))
                    .padding(.top, 14)
                Text("成为队长，和常一起打机的朋友组成一支团队。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 8)
                    .padding(.horizontal, 24)
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(features, id: \.1) { symbol, title, detail in
                        HStack(alignment: .top, spacing: 14) {
                            Image(systemName: symbol)
                                .font(.title2)
                                .foregroundStyle(theme.primaryColor(for: colorScheme))
                                .frame(width: 36)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(title).font(.callout.weight(.semibold))
                                Text(detail).font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 12)
                        .padding(.horizontal, 4)
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.top, 18)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .background(Color(.systemGroupedBackground))
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 9) {
                if user.isPremium {
                    Button("继续") { showForm = true }
                        .buttonStyle(TeamPrimaryButtonStyle(theme: theme))
                    Text("每位玩家在每个游戏中只能加入一个团队")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Button { showPremium = true } label: {
                        Label("需要查分器 PRO", systemImage: "lock.fill")
                    }
                    .buttonStyle(TeamPrimaryButtonStyle(theme: theme))
                    Text("创建团队需要订阅会员，加入团队不需要。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 8)
            .background(.bar)
        }
    }

    private func submit() {
        guard canSubmit, !isSubmitting else { return }
        isSubmitting = true
        errorText = nil
        let payload = TeamCreatePayload(
            game: user.currentMode, displayName: name.teamTrimmed, style: style.teamTrimmed,
            remarks: remarks.teamTrimmed, promotable: promotable)
        let token = user.jwtToken
        Task {
            let result = await CFQTeamServer.createTeam(authToken: token, payload: payload)
            isSubmitting = false
            if result.isEmpty {
                AlertToastModel.shared.toast = AlertToast(
                    displayMode: .hud, type: .complete(.green), title: "创建成功")
                team.refresh(user: user)
                dismiss()
            } else {
                errorText = result
            }
        }
    }
}

private struct TeamCreateForm: View {
    @Environment(\.colorScheme) private var colorScheme

    @Binding var name: String
    @Binding var style: String
    @Binding var remarks: String
    @Binding var promotable: Bool

    let theme: SongGameTheme
    let canSubmit: Bool
    let isSubmitting: Bool
    let errorText: String?
    let onSubmit: () -> Void

    private static let suggestions = ["自由加入", "活跃者优先", "冲分向", "休闲娱乐"]

    var body: some View {
        Form {
            Section {
                HStack {
                    TextField("团队名称", text: $name)
                    TeamCharCounter(count: name.count, limit: TeamFormValidation.nameLimit)
                }
            } header: {
                Text("名称")
            } footer: {
                Text("名称 30 天内只能修改一次。")
            }

            Section {
                HStack {
                    TextField("例如：自由加入", text: $style)
                    TeamCharCounter(count: style.count, limit: TeamFormValidation.styleLimit)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(Self.suggestions, id: \.self) { item in
                            Button(item) { style = item }
                                .font(.subheadline.weight(style == item ? .semibold : .regular))
                                .foregroundStyle(style == item ? theme.primaryColor(for: colorScheme) : Color.primary)
                                .padding(.horizontal, 12)
                                .frame(minHeight: 32)
                                .background(
                                    style == item ? theme.softTintColor(for: colorScheme) : Color(.tertiarySystemFill),
                                    in: .capsule)
                                .buttonStyle(.plain)
                        }
                    }
                }
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
            } header: {
                Text("方针")
            }

            Section {
                VStack(alignment: .trailing, spacing: 4) {
                    ZStack(alignment: .topLeading) {
                        if remarks.isEmpty {
                            Text("常去的机厅、活跃时间、对成员的期待…")
                                .foregroundStyle(.tertiary)
                                .padding(.top, 8)
                                .padding(.leading, 5)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                        TextEditor(text: $remarks)
                            .scrollContentBackground(.hidden)
                            .frame(minHeight: 104)
                            .accessibilityLabel("团队介绍")
                    }
                    TeamCharCounter(count: remarks.count, limit: TeamFormValidation.remarksLimit)
                }
            } header: {
                Text("介绍")
            }

            Section {
                Toggle("出现在推荐列表", isOn: $promotable)
                    .tint(theme.primaryColor(for: colorScheme))
            } footer: {
                Text("关闭后，只能通过团队代码找到团队。")
            }

            if let errorText {
                Section {
                    Text(errorText).foregroundStyle(.red)
                } header: {
                    Text("创建失败")
                }
            }
        }
        .settingsListStyle()
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("团队资料")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("创建", action: onSubmit)
                    .fontWeight(.semibold)
                    .disabled(!canSubmit || isSubmitting)
            }
        }
    }
}
