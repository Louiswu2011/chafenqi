//
//  UserLinkOptionView.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/7/16.
//

import SwiftUI
import AlertToast

struct UserLinkOptionView: View {
    let user: CFQNUser
    @ObservedObject private var alertToast = AlertToastModel.shared

    @State private var isLoading = true
    @State private var isUploading = false
    @State private var bind = ""
    @State private var currentQQ = ""
    @State private var showsEmptyError = false
    @FocusState private var inputFocused: Bool

    private var theme: SongGameTheme { SongGameTheme(currentMode: user.currentMode) }

    private var validationMessage: String? {
        if bind.isEmpty { return showsEmptyError ? SettingsLogic.QQValidation.empty.message : nil }
        return SettingsLogic.validateQQ(bind).message
    }

    var body: some View {
        List {
            Section {
                QQStatusRow(isLoading: isLoading, currentQQ: currentQQ)
            }

            Section {
                QQInputRow(text: $bind, focused: $inputFocused, errorMessage: validationMessage)
                Button(action: uploadOptions) {
                    Text(currentQQ.isEmpty ? "绑定 QQ 号" : "更新绑定 QQ 号")
                }
                .buttonStyle(SettingsPrimaryButtonStyle(theme: theme, isLoading: isUploading))
                .disabled(isUploading)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            } header: {
                Text(currentQQ.isEmpty ? "绑定 QQ 号" : "更换 QQ 号")
            }

            Section {
                QQShareScopeRow(
                    title: "舞萌DX", detail: "B50 数据与单曲成绩",
                    systemName: "music.note", color: SettingsBadgeColor.maimai)
                QQShareScopeRow(
                    title: "中二节奏", detail: "B30 / R10 数据与单曲成绩",
                    systemName: "music.quarternote.3", color: SettingsBadgeColor.chunithm)
            } header: {
                Text("共享范围")
            } footer: {
                Text("绑定 QQ 号即视为同意查分器NEW共享以上信息，不包含登录凭证。")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("账号关联")
        .navigationBarTitleDisplayMode(.inline)
        .toast(isPresenting: $alertToast.show) {
            alertToast.toast
        }
        .task { await loadOptions() }
    }

    private func loadOptions() async {
        let qq = await CFQUserServer.getBindQQ(authToken: user.jwtToken)
        guard !Task.isCancelled else { return }
        currentQQ = qq
        isLoading = false
    }

    private func uploadOptions() {
        let validation = SettingsLogic.validateQQ(bind)
        guard validation == .valid else {
            showsEmptyError = true
            return
        }
        inputFocused = false
        isUploading = true
        let qq = bind
        Task {
            if await CFQUserServer.updateBindQQ(authToken: user.jwtToken, qq: qq) {
                alertToast.toast = AlertToast(displayMode: .hud, type: .complete(.green), title: "数据上传成功")
                await loadOptions()
                bind = ""
                showsEmptyError = false
            } else {
                alertToast.toast = AlertToast(displayMode: .hud, type: .error(.red), title: "数据上传失败")
            }
            isUploading = false
        }
    }
}

private struct QQStatusRow: View {
    let isLoading: Bool
    let currentQQ: String

    var body: some View {
        HStack(spacing: 12) {
            SettingsIconBadge(systemName: "person.crop.circle.fill", color: SettingsBadgeColor.blue)
            VStack(alignment: .leading, spacing: 2) {
                Text("QQ 账号")
                if !isLoading && !currentQQ.isEmpty {
                    Text(currentQQ)
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            if isLoading {
                ProgressView()
            } else {
                SettingsStatusDot(
                    text: currentQQ.isEmpty ? "未绑定" : "已绑定",
                    color: currentQQ.isEmpty ? Color(.systemGray3) : SettingsBadgeColor.green)
            }
        }
    }
}

private struct QQInputRow: View {
    @Binding var text: String
    var focused: FocusState<Bool>.Binding
    let errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                TextField("QQ号", text: $text)
                    .keyboardType(.numberPad)
                    .textContentType(.none)
                    .autocorrectionDisabled(true)
                    .textInputAutocapitalization(.never)
                    .monospacedDigit()
                    .focused(focused)
                if !text.isEmpty {
                    Button {
                        text = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("清除")
                }
            }
            if let errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
    }
}

private struct QQShareScopeRow: View {
    let title: String
    let detail: String
    let systemName: String
    let color: Color

    var body: some View {
        HStack(spacing: 12) {
            SettingsIconBadge(systemName: systemName, color: color)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct UserLinkOptionView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationStack { UserLinkOptionView(user: CFQNUser()) }
    }
}
