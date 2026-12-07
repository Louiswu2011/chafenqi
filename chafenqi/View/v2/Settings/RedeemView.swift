//
//  RedeemView.swift
//  chafenqi
//
//  Created by xinyue on 2023/5/26.
//

import SwiftUI
import AlertToast

struct RedeemView: View {
    @ObservedObject var user: CFQNUser
    @ObservedObject private var toastModel = AlertToastModel.shared

    @State private var code = ""
    @State private var isVerifying = false
    @State private var errorMessage: String?
    @FocusState private var codeFocused: Bool

    private var theme: SongGameTheme { SongGameTheme(currentMode: user.currentMode) }
    private static let afdianURL = URL(string: "https://afdian.com/a/chafenqi")

    var body: some View {
        List {
            Section {
                RedeemStatusCard(
                    isPremium: user.isPremium, premiumUntil: user.premiumUntil)
            }

            Section {
                RedeemCodeField(code: $code, focused: $codeFocused, errorMessage: errorMessage)
                Button {
                    Task { await verify() }
                } label: {
                    Text("兑换")
                }
                .buttonStyle(SettingsPrimaryButtonStyle(theme: theme, isLoading: isVerifying))
                .disabled(isVerifying || code.isEmpty)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            Section {
                if let url = Self.afdianURL {
                    SettingsExternalLinkRow(
                        title: "前往爱发电获取兑换码", systemName: "heart.fill",
                        color: SettingsBadgeColor.pink, destination: url)
                }
                NavigationLink {
                    NotPremiumView()
                } label: {
                    SettingsRowLabel(
                        title: "了解 PRO 完整权益", systemName: "crown.fill", color: SettingsBadgeColor.amber)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(user.isPremium ? "续费会员" : "兑换会员")
        .navigationBarTitleDisplayMode(.inline)
        .toast(isPresenting: $toastModel.show, duration: 1, tapToDismiss: true) {
            toastModel.toast
        }
        .onChange(of: code) { _, newValue in
            let normalized = SettingsLogic.normalizeRedeemCode(newValue)
            if normalized != newValue { code = normalized }
            if errorMessage != nil { errorMessage = nil }
        }
    }

    private func verify() async {
        codeFocused = false
        isVerifying = true
        defer { isVerifying = false }
        do {
            let result = try await CFQUserServer.redeem(authToken: user.jwtToken, code: code)
            if result.isEmpty {
                errorMessage = nil
                code = ""
                toastModel.toast = AlertToast(
                    displayMode: .hud, type: .complete(.green), title: "兑换成功", subTitle: "刷新即可生效")
            } else {
                errorMessage = "兑换码无效，请检查是否输入错误"
            }
        } catch {
            errorMessage = "兑换码无效，请检查是否输入错误"
        }
    }
}

private struct RedeemStatusCard: View {
    let isPremium: Bool
    let premiumUntil: TimeInterval

    var body: some View {
        let subtitle = SettingsLogic.membershipSubtitle(isPremium: isPremium, premiumUntil: premiumUntil)
        HStack(spacing: 12) {
            SettingsIconBadge(
                systemName: "crown.fill",
                color: isPremium ? SettingsBadgeColor.amber : SettingsBadgeColor.slate)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text("查分器 PRO").font(.headline)
                    if isPremium { SettingsProCapsule() }
                }
                Text(subtitle.isEmpty ? "兑换后可解锁详细数据、出勤记录、排行榜等功能" : subtitle)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
        .listRowBackground(
            isPremium
                ? SettingsBadgeColor.amber.opacity(0.14)
                : Color(.secondarySystemGroupedBackground))
    }
}

private struct RedeemCodeField: View {
    @Binding var code: String
    var focused: FocusState<Bool>.Binding
    let errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            TextField("输入兑换码", text: $code)
                .font(.body.monospaced())
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled(true)
                .focused(focused)
            if let errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
    }
}
