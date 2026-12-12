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
    /// True while the hand-off animation runs; `RootView` keeps this view on screen until it ends.
    @Binding var isHandingOff: Bool
    @ObservedObject private var alertToast = AlertToastModel.shared
    @StateObject private var model: LoginFlowModel

    @State private var username = ""
    @State private var password = ""
    @State private var isRevealed = false
    @State private var showRegister = false
    @State private var ambientPhase: LoginAmbientPhase = .idle
    @State private var contentHidden = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var focus: LoginField?

    init(user: CFQNUser, isHandingOff: Binding<Bool> = .constant(false)) {
        _user = ObservedObject(wrappedValue: user)
        _isHandingOff = isHandingOff
        _model = StateObject(wrappedValue: LoginFlowModel(
            setToken: { user.jwtToken = $0 },
            loadAccount: { try await user.login(username: $0, forceReload: $1) },
            discardSession: { user.logout() }))
    }

    private var theme: SongGameTheme { SongGameTheme(isMaimai: user.currentMode == 1) }
    private var ambient: LoginAmbientState {
        LoginAmbientState(phase: ambientPhase, contentHidden: contentHidden,
                          isMaimai: user.currentMode == 1, useVersionTheme: user.homeUseCurrentVersionTheme)
    }
    private var loadFraction: Double {
        LoginLoadProgress.fraction(for: model.stagePrompt ?? user.loadPrompt)
    }
    private var canSubmit: Bool { !username.isEmpty && !password.isEmpty }

    var body: some View {
        NavigationStack {
            LoginPageScaffold(isLoading: model.isBusy, focusedField: focus, ambient: ambient) {
                LoginPageContent(user: user, model: model, title: "查分器 NEW", theme: theme, contentHidden: contentHidden) { form }
            }
            .navigationTitle("登录")
            .navigationDestination(isPresented: $showRegister) {
                LoginRegisterPage(user: user, model: model, username: $username, theme: theme, ambient: ambient)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: model.isBusy)
        .animation(.easeInOut(duration: 0.2), value: model.inlineError)
        .onChange(of: username) {
            model.clearInlineError()
            model.usernameDidChange()
        }
        .onChange(of: password) { model.clearInlineError() }
        .onChange(of: model.inlineError) { _, error in
            if error == .credentialsMismatch { loginAnnounce(error?.message) }
        }
        .onChange(of: showRegister) {
            // The model is shared with the register page: don't leak its error / availability across pages.
            model.clearInlineError()
            model.usernameDidChange()
        }
        .onChange(of: model.notice) { _, notice in present(notice) }
        .onChange(of: model.phase) { _, phase in
            switch phase {
            case .editing: setAmbient(.idle)
            case .loading: setAmbient(.loading(progress: loadFraction))
            case .finished: beginHandoff()
            }
        }
        .onChange(of: loadFraction) { _, fraction in
            guard model.phase == .loading else { return }
            setAmbient(.loading(progress: fraction))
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
                    isError: model.inlineError == .credentialsMismatch, hasTrailing: false) {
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
                    isError: model.inlineError == .credentialsMismatch, hasTrailing: true) {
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

            if let error = model.inlineError, error == .credentialsMismatch {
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

    private func setAmbient(_ phase: LoginAmbientPhase) {
        withAnimation(.easeInOut(duration: 0.45)) { ambientPhase = phase }
    }

    /// Spreads the ambient header into the home header, fades the content out, then flips `didLogin`
    /// part-way through so the home screen fades in over the spreading glow.
    private func beginHandoff() {
        guard !isHandingOff else { return }
        isHandingOff = true
        let reduce = reduceMotion
        let animation: Animation = reduce ? .easeInOut(duration: 0.35) : .timingCurve(0.22, 1, 0.36, 1, duration: 1.2)
        withAnimation(animation, completionCriteria: .logicallyComplete) {
            ambientPhase = .spread
            contentHidden = true
        } completion: {
            isHandingOff = false
        }
        let account = username
        let user = user
        // Unstructured on purpose: it must outlive this view being pushed off-screen.
        Task { @MainActor in
            if !reduce { try? await Task.sleep(for: .milliseconds(550)) }
            withAnimation(.easeOut(duration: 0.5)) {
                user.username = account
                user.didLogin = true
            }
            // Fallback in case the animation completion above was lost; idempotent with it.
            try? await Task.sleep(for: .milliseconds(1500))
            isHandingOff = false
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
