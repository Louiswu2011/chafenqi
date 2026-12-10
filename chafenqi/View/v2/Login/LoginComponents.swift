//
//  LoginComponents.swift
//  chafenqi
//
//  Reusable building blocks of the redesigned login and register pages.
//

import SwiftUI
import AlertToast

enum LoginPalette {
    static func color(_ hex: UInt, _ opacity: Double = 1) -> Color {
        Color(.sRGB,
              red: Double((hex >> 16) & 0xFF) / 255,
              green: Double((hex >> 8) & 0xFF) / 255,
              blue: Double(hex & 0xFF) / 255,
              opacity: opacity)
    }

    static func red(_ scheme: ColorScheme) -> Color { color(scheme == .dark ? 0xFF6961 : 0xD92D20) }
    static func green(_ scheme: ColorScheme) -> Color { color(scheme == .dark ? 0x4CD98A : 0x1E9E5A) }
}

/// Scroll anchor of the primary button; the scaffold keeps it visible while a field is focused.
let loginSubmitScrollID = "login.submitRow"

extension LoginRegistrationRule {
    var text: String {
        switch self {
        case .username: return "用户名 2–32 位，可用字母、数字、_ 和 -"
        case .passwordLength: return "密码至少 8 位"
        case .passwordMix: return "密码同时包含字母和数字"
        case .passwordsMatch: return "两次输入的密码一致"
        }
    }
}

// MARK: - Ambient / hand-off state

/// Ambient phase and the "content faded out" flag. Owned by `LoginView` so both pages show the same state.
struct LoginAmbientState: Equatable {
    var phase: LoginAmbientPhase = .idle
    var contentHidden = false
    var isMaimai: Bool
    var useVersionTheme: Bool
}

// MARK: - Scaffold

/// Scrollable page with the ambient header, the 680pt iPad width cap and keyboard handling.
struct LoginPageScaffold<Content: View>: View {
    let isLoading: Bool
    let focusedField: LoginField?
    let ambient: LoginAmbientState
    @ViewBuilder let content: Content
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var layout: LoginAmbientLayout {
        let home = HomeNameplateStyle.resolve(isMaimai: ambient.isMaimai, useVersionTheme: ambient.useVersionTheme, isDark: colorScheme == .dark)
        let resolved = LoginAmbientLayout.resolve(phase: ambient.phase, defaultIsMaimai: ambient.isMaimai, isDark: colorScheme == .dark, home: home)
        guard reduceMotion else { return resolved }
        let idle = LoginAmbientLayout.resolve(phase: .idle, defaultIsMaimai: ambient.isMaimai, isDark: colorScheme == .dark, home: home)
        return resolved.keepingGeometry(of: idle)
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) { content }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                    .frame(maxWidth: 680)
                    .frame(maxWidth: .infinity)
                    .background(alignment: .top) {
                        LoginAmbientBackground(layout: layout, primaryIsMaimai: ambient.isMaimai, isSpread: ambient.phase == .spread)
                            .ignoresSafeArea(edges: .top)
                    }
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .onChange(of: focusedField) { _, field in
                guard field != nil else { return }
                withAnimation { proxy.scrollTo(loginSubmitScrollID, anchor: .bottom) }
            }
        }
        .toolbarBackground(.hidden, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .principal) { Text("").accessibilityHidden(true) } }
        .navigationBarBackButtonHidden(ambient.contentHidden)
        .modifier(LoginMoreMenu(isHidden: isLoading || ambient.contentHidden))
    }
}

// MARK: - Shared page body

/// Hero plus either the loading section or the page's form; shared by the login and register pages.
struct LoginPageContent<Form: View>: View {
    @ObservedObject var user: CFQNUser
    @ObservedObject var model: LoginFlowModel
    let title: String
    let theme: SongGameTheme
    var contentHidden = false
    @ViewBuilder let form: Form

    private var prompt: String { model.stagePrompt ?? user.loadPrompt }

    private var heroSubtitle: String? {
        guard model.isBusy else { return nil }
        return model.isRetrying ? "重试中…" : LoginLoadProgress.displayText(prompt)
    }

    var body: some View {
        VStack(spacing: 0) {
            LoginHero(title: title, subtitle: heroSubtitle, theme: theme)
            if model.isBusy {
                LoginLoadingSection(fraction: LoginLoadProgress.fraction(for: prompt), theme: theme, onCancel: model.cancel)
            } else {
                form
                    .transition(.opacity.combined(with: .offset(y: 8)))
            }
        }
        .opacity(contentHidden ? 0 : 1)
        .allowsHitTesting(!contentHidden)
        .animation(.easeOut(duration: 0.35), value: contentHidden)
    }
}

// MARK: - Hero

struct LoginHero: View {
    let title: String
    let subtitle: String?
    let theme: SongGameTheme
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 0) {
            Image("Icon")
                .resizable()
                .aspectRatio(1, contentMode: .fit)
                .frame(width: 88, height: 88)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(colorScheme == .dark ? Color.white.opacity(0.13) : Color.black.opacity(0.08), lineWidth: 0.5)
                }
                .shadow(color: SongGameTheme.maimai.primaryColor(for: colorScheme).opacity(0.30), radius: 11, y: 10)
                .shadow(color: .black.opacity(0.08), radius: 3, y: 2)
                .accessibilityHidden(true)
            Text(title)
                .font(.title.bold())
                .multilineTextAlignment(.center)
                .padding(.top, 20)
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 6)
                    .transition(.opacity)
            }
        }
        .padding(.top, 34)
    }
}

// MARK: - Field card

struct LoginFieldCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) { content }
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct LoginRowSeparator: View {
    var body: some View {
        Rectangle().fill(Color(.separator)).frame(height: 0.5)
    }
}

struct LoginFieldRow<Field: View, Trailing: View>: View {
    let icon: String
    let theme: SongGameTheme
    let isFocused: Bool
    let isError: Bool
    let hasTrailing: Bool
    @ViewBuilder let field: Field
    @ViewBuilder let trailing: Trailing
    @Environment(\.colorScheme) private var colorScheme

    private var iconStyle: AnyShapeStyle {
        if isError { return AnyShapeStyle(LoginPalette.red(colorScheme)) }
        if isFocused { return AnyShapeStyle(theme.primaryColor(for: colorScheme)) }
        return AnyShapeStyle(.tertiary)
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(iconStyle)
                .frame(width: 22)
                .accessibilityHidden(true)
            field.font(.body)
                .accessibilityHint(isError ? "有错误" : "")
            trailing
        }
        .padding(.leading, 16)
        .padding(.trailing, hasTrailing ? 6 : 16)
        .frame(minHeight: 52)
    }
}

/// Password input that swaps `SecureField` and `TextField` while keeping the same focus slot.
struct LoginPasswordField: View {
    let placeholder: String
    @Binding var text: String
    let isRevealed: Bool
    let contentType: UITextContentType
    let field: LoginField
    var focus: FocusState<LoginField?>.Binding
    var accessibilityID: String?

    var body: some View {
        Group {
            if isRevealed {
                TextField(placeholder, text: $text)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused(focus, equals: field)
            } else {
                SecureField(placeholder, text: $text)
                    .focused(focus, equals: field)
            }
        }
        .textContentType(contentType)
        #if DEBUG
        .accessibilityIdentifier(accessibilityID ?? "")
        #endif
    }
}

struct LoginRevealButton: View {
    @Binding var isRevealed: Bool
    let onToggle: () -> Void

    var body: some View {
        Button {
            isRevealed.toggle()
            onToggle()
        } label: {
            Image(systemName: isRevealed ? "eye.slash" : "eye")
                .foregroundStyle(.tertiary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isRevealed ? "隐藏密码" : "显示密码")
    }
}

extension LoginUsernameAvailability {
    /// VoiceOver text announced when the result arrives; nil for states that need no announcement.
    var announcement: String? {
        switch self {
        case .available: return "用户名可以使用"
        case .taken: return "用户名已被占用"
        default: return nil
        }
    }
}

/// Posts a VoiceOver announcement for a newly shown inline error or availability result.
@MainActor func loginAnnounce(_ text: String?) {
    guard let text else { return }
    AccessibilityNotification.Announcement(text).post()
}

struct LoginAvailabilityBadge: View {
    let availability: LoginUsernameAvailability
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Group {
            switch availability {
            case .checking:
                HStack(spacing: 6) {
                    ProgressView().controlSize(.small)
                    Text("检查中").foregroundStyle(.tertiary)
                }
            case .available:
                Label("可以使用", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(LoginPalette.green(colorScheme))
            case .taken:
                Label("已被占用", systemImage: "xmark.circle.fill")
                    .foregroundStyle(LoginPalette.red(colorScheme))
            default:
                EmptyView()
            }
        }
        .font(.footnote.weight(.semibold))
        .padding(.trailing, 10)
    }
}

// MARK: - Messages and rules

struct LoginInlineMessage: View {
    let text: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Label(text, systemImage: "exclamationmark.circle.fill")
            .font(.footnote)
            .foregroundStyle(LoginPalette.red(colorScheme))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .transition(.opacity)
    }
}

struct LoginRulesList: View {
    let states: [(rule: LoginRegistrationRule, state: LoginRuleState)]
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(states, id: \.rule) { item in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: icon(item.state)).foregroundStyle(iconStyle(item.state))
                    Text(item.rule.text).foregroundStyle(item.state == .violated ? AnyShapeStyle(LoginPalette.red(colorScheme)) : AnyShapeStyle(.secondary))
                }
                .accessibilityElement(children: .combine)
                .accessibilityValue(accessibilityState(item.state))
            }
        }
        .font(.footnote)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.top, 12)
    }

    private func icon(_ state: LoginRuleState) -> String {
        switch state {
        case .pending: return "circle"
        case .satisfied: return "checkmark.circle.fill"
        case .violated: return "xmark.circle.fill"
        }
    }

    private func iconStyle(_ state: LoginRuleState) -> AnyShapeStyle {
        switch state {
        case .pending: return AnyShapeStyle(.tertiary)
        case .satisfied: return AnyShapeStyle(LoginPalette.green(colorScheme))
        case .violated: return AnyShapeStyle(LoginPalette.red(colorScheme))
        }
    }

    private func accessibilityState(_ state: LoginRuleState) -> String {
        switch state {
        case .pending: return "未检查"
        case .satisfied: return "已满足"
        case .violated: return "未满足"
        }
    }
}

// MARK: - Switch row

struct LoginSwitchRow: View {
    let prompt: String
    let actionTitle: String
    let theme: SongGameTheme
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 4) {
            Text(prompt).foregroundStyle(.secondary)
            Button(action: action) {
                Text(actionTitle)
                    .fontWeight(.semibold)
                    .foregroundStyle(theme.accessibleTextColor(for: colorScheme))
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .font(.subheadline)
        .padding(.top, 8)
    }
}

// MARK: - Loading

struct LoginProgressBar: View {
    let fraction: Double
    let theme: SongGameTheme
    @Environment(\.colorScheme) private var colorScheme

    private static let width: CGFloat = 184

    var body: some View {
        Capsule()
            .fill(Color(.systemFill))
            .frame(width: Self.width, height: 5)
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(theme.primaryColor(for: colorScheme))
                    .frame(width: Self.width * min(max(fraction, 0), 1))
            }
            .animation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.45), value: fraction)
            .accessibilityElement()
            .accessibilityLabel("加载进度")
            .accessibilityValue("\(Int((min(max(fraction, 0), 1) * 100).rounded()))%")
    }
}

struct LoginLoadingSection: View {
    let fraction: Double
    let theme: SongGameTheme
    let onCancel: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            LoginProgressBar(fraction: fraction, theme: theme)
            Button("取消", action: onCancel)
                .font(.subheadline)
                .frame(minHeight: 44)
                .padding(.top, 22)
        }
        .padding(.top, 28)
        .transition(.opacity)
    }
}

// MARK: - More menu

struct LoginMoreMenu: ViewModifier {
    let isHidden: Bool
    @State private var showResetAlert = false

    func body(content: Content) -> some View {
        content
            .toolbar {
                if !isHidden {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            NavigationLink {
                                LogView()
                            } label: {
                                Label("调试输出", systemImage: "terminal")
                            }
                            Button(role: .destructive) {
                                showResetAlert = true
                            } label: {
                                Label("重置本地数据…", systemImage: "arrow.counterclockwise")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                        .accessibilityLabel("更多")
                    }
                }
            }
            .alert("重置本地数据？", isPresented: $showResetAlert) {
                Button("取消", role: .cancel) {}
                Button("重置", role: .destructive) {
                    UserDefaults.standard.set(true, forKey: "shouldForceReload")
                    AlertToastModel.shared.present(AlertToast(displayMode: .hud, type: .complete(.green), title: "已重置", subTitle: "下次登录时重新下载数据"))
                }
            } message: {
                Text("下次登录时会重新下载曲库、封面索引和成绩缓存，账号与云端数据不受影响。登录出现异常时再使用。")
            }
    }
}
