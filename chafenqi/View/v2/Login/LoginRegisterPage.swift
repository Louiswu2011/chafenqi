//
//  LoginRegisterPage.swift
//  chafenqi
//
//  Register page, pushed on top of the login page. Shares the flow model and username with it.
//

import SwiftUI

struct LoginRegisterPage: View {
    @ObservedObject var user: CFQNUser
    @ObservedObject var model: LoginFlowModel
    @Binding var username: String
    let theme: SongGameTheme

    @Environment(\.dismiss) private var dismiss
    @State private var password = ""
    @State private var confirm = ""
    @State private var isRevealed = false
    @State private var touched: Set<LoginField> = []
    @FocusState private var focus: LoginField?

    private var isBusy: Bool { model.phase != .editing }

    private var ruleStates: [(rule: LoginRegistrationRule, state: LoginRuleState)] {
        LoginRegistrationRule.allCases.map {
            ($0, LoginRegistrationRules.state(of: $0, username: username, password: password, confirm: confirm, touched: touched))
        }
    }

    private func isViolated(_ rule: LoginRegistrationRule) -> Bool {
        ruleStates.first(where: { $0.rule == rule })?.state == .violated
    }

    private var canSubmit: Bool {
        guard LoginRegistrationRule.allCases.allSatisfy({
            LoginRegistrationRules.isSatisfied($0, username: username, password: password, confirm: confirm)
        }) else { return false }
        switch model.availability {
        case .checking, .taken, .invalidFormat: return false
        default: return true
        }
    }

    private var heroSubtitle: String? {
        guard isBusy else { return nil }
        return model.isRetrying ? "重试中…" : LoginLoadProgress.displayText(model.stagePrompt ?? user.loadPrompt)
    }

    var body: some View {
        LoginPageScaffold(isLoading: isBusy, focusedField: focus) {
            LoginHero(title: "创建查分器账号", subtitle: heroSubtitle, theme: theme)
            if isBusy {
                LoginLoadingSection(
                    fraction: LoginLoadProgress.fraction(for: model.stagePrompt ?? user.loadPrompt),
                    theme: theme, onCancel: model.cancel)
            } else {
                form
                    .transition(.opacity.combined(with: .offset(y: 8)))
            }
        }
        .navigationTitle("注册")
        .animation(.easeInOut(duration: 0.25), value: isBusy)
        .animation(.easeInOut(duration: 0.2), value: model.inlineError)
        .onChange(of: focus) { old, _ in
            guard let old else { return }
            touched.insert(old)
            if old == .username {
                let name = username
                Task { await model.checkAvailability(username: name) }
            }
        }
        .onChange(of: username) {
            model.clearInlineError()
            model.usernameDidChange()
        }
        .onChange(of: password) { model.clearInlineError() }
        .onChange(of: confirm) { model.clearInlineError() }
    }

    private var form: some View {
        VStack(spacing: 0) {
            LoginFieldCard {
                LoginFieldRow(
                    icon: "person", theme: theme, isFocused: focus == .username,
                    isError: model.inlineError?.fields.contains(.username) == true || isViolated(.username),
                    hasTrailing: model.availability != .idle) {
                    TextField("用户名", text: $username)
                        .textContentType(.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focus, equals: .username)
                        .submitLabel(.next)
                        .onSubmit { focus = .password }
                } trailing: {
                    LoginAvailabilityBadge(availability: model.availability)
                }
                LoginRowSeparator()
                LoginFieldRow(
                    icon: "lock", theme: theme, isFocused: focus == .password,
                    isError: isViolated(.passwordLength) || isViolated(.passwordMix), hasTrailing: true) {
                    LoginPasswordField(placeholder: "密码", text: $password, isRevealed: isRevealed,
                                       contentType: .newPassword, field: .password, focus: $focus)
                        .submitLabel(.next)
                        .onSubmit { focus = .confirm }
                } trailing: {
                    LoginRevealButton(isRevealed: $isRevealed) { Task { focus = .password } }
                }
                LoginRowSeparator()
                LoginFieldRow(
                    icon: "lock.rotation", theme: theme, isFocused: focus == .confirm,
                    isError: isViolated(.passwordsMatch), hasTrailing: false) {
                    LoginPasswordField(placeholder: "确认密码", text: $confirm, isRevealed: isRevealed,
                                       contentType: .newPassword, field: .confirm, focus: $focus)
                        .submitLabel(.go)
                        .onSubmit { if canSubmit { submit() } }
                } trailing: {
                    EmptyView()
                }
            }
            .padding(.top, 30)

            if let error = model.inlineError {
                LoginInlineMessage(text: error.message)
            }
            LoginRulesList(states: ruleStates)

            Button("注册并登录", action: submit)
                .buttonStyle(SettingsPrimaryButtonStyle(theme: theme))
                .disabled(!canSubmit)
                .padding(.top, 20)
                .id(loginSubmitScrollID)
            LoginSwitchRow(prompt: "已有账号？", actionTitle: "登录", theme: theme) { dismiss() }
        }
    }

    private func submit() {
        focus = nil
        model.submitRegister(username: username, password: password)
    }
}
