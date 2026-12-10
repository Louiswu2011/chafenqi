//
//  LoginView.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/3/22.
//

import SwiftUI
import AlertToast
import FirebaseAnalyticsSwift

struct LoginView: View {
    @ObservedObject var user: CFQNUser
    /// Reserved for the hand-off animation into the main interface.
    @Binding var isHandingOff: Bool
    @ObservedObject private var alertToast = AlertToastModel.shared
    @StateObject private var model: LoginFlowModel

    @State private var username = ""
    @State private var password = ""
    @State private var isRevealed = false
    @State private var showRegister = false
    @FocusState private var focus: LoginField?

    init(user: CFQNUser, isHandingOff: Binding<Bool> = .constant(false)) {
        _user = ObservedObject(wrappedValue: user)
        _isHandingOff = isHandingOff
        _model = StateObject(wrappedValue: LoginFlowModel(
            setToken: { user.jwtToken = $0 },
            loadAccount: { try await user.login(username: $0, forceReload: $1) }))
    }

    private var theme: SongGameTheme { SongGameTheme(isMaimai: user.currentMode == 1) }
    private var isBusy: Bool { model.phase != .editing }
    private var canSubmit: Bool { !username.isEmpty && !password.isEmpty }

    private var heroSubtitle: String? {
        guard isBusy else { return nil }
        return model.isRetrying ? "重试中…" : LoginLoadProgress.displayText(model.stagePrompt ?? user.loadPrompt)
    }

    var body: some View {
        NavigationStack {
            LoginPageScaffold(isLoading: isBusy, focusedField: focus) {
                LoginHero(title: "查分器 NEW", subtitle: heroSubtitle, theme: theme)
                if isBusy {
                    LoginLoadingSection(
                        fraction: LoginLoadProgress.fraction(for: model.stagePrompt ?? user.loadPrompt),
                        theme: theme, onCancel: model.cancel)
                } else {
                    form
                        .transition(.opacity.combined(with: .offset(y: 8)))
                }
            }
            .navigationTitle("登录")
            .navigationDestination(isPresented: $showRegister) {
                LoginRegisterPage(user: user, model: model, username: $username, theme: theme)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: isBusy)
        .animation(.easeInOut(duration: 0.2), value: model.inlineError)
        .onChange(of: username) {
            model.clearInlineError()
            model.usernameDidChange()
        }
        .onChange(of: password) { model.clearInlineError() }
        .onChange(of: model.notice) { _, notice in present(notice) }
        .onChange(of: model.phase) { _, phase in
            guard phase == .finished else { return }
            withAnimation {
                user.username = username
                user.didLogin = true
            }
        }
        .toast(isPresenting: $alertToast.show, duration: 1, tapToDismiss: true) {
            alertToast.toast
        }
        .alert(isPresented: $alertToast.alertShow) {
            alertToast.alert
        }
        .analyticsScreen(name: "login_screen")
    }

    private var form: some View {
        VStack(spacing: 0) {
            LoginFieldCard {
                LoginFieldRow(
                    icon: "person", theme: theme, isFocused: focus == .username,
                    isError: model.inlineError?.fields.contains(.username) == true, hasTrailing: false) {
                    TextField("用户名", text: $username)
                        .textContentType(.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focus, equals: .username)
                        .submitLabel(.next)
                        .onSubmit { focus = .password }
                        #if DEBUG
                        .accessibilityIdentifier("login.username")
                        #endif
                } trailing: {
                    EmptyView()
                }
                LoginRowSeparator()
                LoginFieldRow(
                    icon: "lock", theme: theme, isFocused: focus == .password,
                    isError: model.inlineError?.fields.contains(.password) == true, hasTrailing: true) {
                    LoginPasswordField(placeholder: "密码", text: $password, isRevealed: isRevealed,
                                       contentType: .password, field: .password, focus: $focus,
                                       accessibilityID: "login.password")
                        .submitLabel(.go)
                        .onSubmit { if canSubmit { submit() } }
                } trailing: {
                    LoginRevealButton(isRevealed: $isRevealed) { Task { focus = .password } }
                }
            }
            .padding(.top, 30)

            if let error = model.inlineError {
                LoginInlineMessage(text: error.message)
            }

            Button("登录", action: submit)
                .buttonStyle(SettingsPrimaryButtonStyle(theme: theme))
                .disabled(!canSubmit)
                .padding(.top, 20)
                .id(loginSubmitScrollID)
                #if DEBUG
                .accessibilityIdentifier("login.submit")
                #endif
            LoginSwitchRow(prompt: "还没有账号？", actionTitle: "注册", theme: theme) { showRegister = true }
        }
    }

    private func submit() {
        focus = nil
        model.submitLogin(username: username, password: password)
    }

    private func present(_ notice: LoginNotice?) {
        guard let notice else { return }
        switch notice {
        case .toast(let title, let subtitle):
            alertToast.toast = AlertToast(displayMode: .hud, type: .error(.red), title: title, subTitle: subtitle)
            alertToast.show = true
        case .associationFailed(let list):
            alertToast.alert = Alert(title: Text("关联歌曲出错"), message: Text("未在歌曲列表中找到以下歌曲：\n" + list.joined(separator: "\n")))
        }
        model.notice = nil
    }
}

struct LoginView_Previews: PreviewProvider {
    static var previews: some View {
        LoginView(user: CFQNUser())
    }
}

extension String {
    func isAlphanumeric() -> Bool {
        return self.rangeOfCharacter(from: CharacterSet.alphanumerics.inverted) == nil && self != ""
    }
    
    var isNumber: Bool {
        let chars = CharacterSet(charactersIn: "0123456789")
        return CharacterSet(charactersIn: self).isSubset(of: chars)
    }

    func isAlphanumeric(ignoreDiacritics: Bool = false) -> Bool {
        if ignoreDiacritics {
            return self.range(of: "[^a-zA-Z0-9]", options: .regularExpression) == nil && self != ""
        }
        else {
            return self.isAlphanumeric()
        }
    }

}
