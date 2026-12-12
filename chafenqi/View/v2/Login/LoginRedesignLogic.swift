//
//  LoginRedesignLogic.swift
//  chafenqi
//
//  Pure validation / classification logic for the redesigned login & register flow.
//

import SwiftUI

enum LoginRegistrationRule: CaseIterable, Hashable { case username, passwordLength, passwordMix, passwordsMatch }
enum LoginRuleState: Equatable { case pending, satisfied, violated }
enum LoginField: Hashable { case username, password, confirm }

enum LoginRegistrationRules {
    /// Mirrors the backend `USERNAME_REGEX` (`^[A-Za-z0-9_-]{2,32}$`); no trimming.
    static func isValidUsername(_ s: String) -> Bool {
        let scalars = Array(s.unicodeScalars)
        guard (2...32).contains(scalars.count) else { return false }
        return scalars.allSatisfy { c in
            (c.value >= 0x30 && c.value <= 0x39) || (c.value >= 0x41 && c.value <= 0x5A) ||
            (c.value >= 0x61 && c.value <= 0x7A) || c == "_" || c == "-"
        }
    }

    static func isSatisfied(_ rule: LoginRegistrationRule, username: String, password: String, confirm: String) -> Bool {
        switch rule {
        case .username:
            return isValidUsername(username)
        case .passwordLength:
            return password.count >= 8
        case .passwordMix:
            return password.contains(where: { $0.isLetter }) && password.unicodeScalars.contains(where: { $0.value >= 0x30 && $0.value <= 0x39 })
        case .passwordsMatch:
            return !confirm.isEmpty && confirm == password
        }
    }

    private static func field(for rule: LoginRegistrationRule) -> LoginField {
        switch rule {
        case .username: return .username
        case .passwordLength, .passwordMix: return .password
        case .passwordsMatch: return .confirm
        }
    }

    /// Satisfied -> satisfied; unsatisfied and its field has been blurred -> violated; otherwise pending.
    static func state(of rule: LoginRegistrationRule, username: String, password: String, confirm: String, touched: Set<LoginField>) -> LoginRuleState {
        if isSatisfied(rule, username: username, password: password, confirm: confirm) { return .satisfied }
        return touched.contains(field(for: rule)) ? .violated : .pending
    }
}

enum LoginUsernameAvailability: Equatable { case idle, checking, available, taken, invalidFormat, unknown }

extension LoginUsernameAvailability {
    static func classify(statusCode: Int, body: String) -> LoginUsernameAvailability {
        if statusCode == 200 { return .available }
        if statusCode == 409 || body.trimmingCharacters(in: .whitespacesAndNewlines) == "NOT UNIQUE" { return .taken }
        if statusCode == 400 && body.contains("用户名") { return .invalidFormat }
        return .unknown
    }
}

enum LoginInlineError: Equatable {
    case credentialsMismatch, usernameTaken, usernameInvalid

    var message: String {
        switch self {
        case .credentialsMismatch: return "用户名或密码错误，请检查后重试"
        case .usernameTaken: return "该用户名已被占用，换一个试试"
        case .usernameInvalid: return "用户名只能用 2–32 位字母、数字、_ 和 -"
        }
    }

    var fields: Set<LoginField> {
        switch self {
        case .credentialsMismatch: return [.username, .password]
        case .usernameTaken, .usernameInvalid: return [.username]
        }
    }

    /// Only these three errors become inline hints; everything else returns nil (shown as a toast).
    static func from(_ error: Error) -> LoginInlineError? {
        guard let err = error as? CFQServerError else { return nil }
        switch err {
        case .CredentialsMismatchError:
            return .credentialsMismatch
        case .UsernameOccupiedError:
            return .usernameTaken
        case .unexpectedStatus(let code, let message):
            if code == 409 { return .usernameTaken }
            if code == 400 && message.contains("用户名") { return .usernameInvalid }
            return nil
        default:
            return nil
        }
    }
}

enum LoginLoadProgress {
    private static let stages: [(prefix: String, fraction: Double)] = [
        ("检查用户名和密码", 0.12), ("检查用户名是否可用", 0.06), ("创建账号", 0.10),
        ("检查持久化数据", 0.24), ("获取游戏与账号数据", 0.40), ("关联歌曲信息", 0.56),
        ("同步本地存储", 0.72), ("更新本地缓存", 0.86), ("同步用户设置", 0.96)
    ]

    static func fraction(for prompt: String) -> Double {
        let text = displayText(prompt)
        return stages.first(where: { text.hasPrefix($0.prefix) })?.fraction ?? 0
    }

    /// "..." -> "…", surrounding whitespace removed.
    static func displayText(_ prompt: String) -> String {
        prompt.replacingOccurrences(of: "...", with: "…").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - Ambient header (idle -> loading -> spread into the home header)

enum LoginAmbientPhase: Equatable { case idle, loading(progress: Double), spread }

struct LoginAmbientBlob: Equatable {
    var color: HomeColorStop
    var center: UnitPoint
    var endRadius: CGFloat
    var scaleX: CGFloat
    var scaleY: CGFloat
    var opacity: Double
}

struct LoginAmbientLayout: Equatable {
    var maimai: LoginAmbientBlob
    var chunithm: LoginAmbientBlob
    var height: CGFloat
    /// Multiplier of the top tint of the wash; `washClearStop` is where the wash turns transparent.
    var washFactor: Double
    var washClearStop: Double

    static func resolve(phase: LoginAmbientPhase, defaultIsMaimai: Bool, isDark: Bool, home: HomeNameplateStyle) -> LoginAmbientLayout {
        var maimai = LoginAmbientBlob(
            color: isDark ? HomeColorStop(red255: 0x4D, green255: 0xA3, blue255: 0xFF, opacity: 0.34)
                          : HomeColorStop(red255: 0x2F, green255: 0x7C, blue255: 0xF6, opacity: 0.30),
            center: UnitPoint(x: 0.12, y: 0.04), endRadius: 204, scaleX: 1, scaleY: 1, opacity: 1)
        var chunithm = LoginAmbientBlob(
            color: isDark ? HomeColorStop(red255: 0xF5, green255: 0xB8, blue255: 0x2E, opacity: 0.26)
                          : HomeColorStop(red255: 0xEB, green255: 0xA8, blue255: 0x00, opacity: 0.26),
            center: UnitPoint(x: 0.90, y: 0.18), endRadius: 204, scaleX: 1, scaleY: 1, opacity: 1)
        var layout = LoginAmbientLayout(maimai: maimai, chunithm: chunithm, height: 400, washFactor: 1.0, washClearStop: 0.42)

        func update(primary: (inout LoginAmbientBlob) -> Void, secondary: (inout LoginAmbientBlob) -> Void) {
            if defaultIsMaimai { primary(&maimai); secondary(&chunithm) } else { primary(&chunithm); secondary(&maimai) }
        }

        switch phase {
        case .idle:
            break
        case .loading(let progress):
            let p = CGFloat(min(max(progress, 0), 1))
            update(primary: { $0.scaleX = 1 + 0.32 * p; $0.scaleY = 1 + 0.32 * p },
                   secondary: { $0.opacity = 0.45 })
        case .spread:
            update(primary: {
                $0.center = UnitPoint(x: 0.42, y: 0.09); $0.scaleX = 1.75; $0.scaleY = 0.95
                $0.color = home.ambientPrimary; $0.opacity = 1
            }, secondary: { $0.color = home.ambientSecondary; $0.opacity = 1 })
            layout.height = 300
            layout.washFactor = 0.3
            layout.washClearStop = 0.52
        }
        layout.maimai = maimai
        layout.chunithm = chunithm
        return layout
    }

    /// Reduce Motion: keep this layout's colors and opacities, but take positions, scales and height from `base`.
    func keepingGeometry(of base: LoginAmbientLayout) -> LoginAmbientLayout {
        var result = self
        for keyPath in [\LoginAmbientLayout.maimai, \LoginAmbientLayout.chunithm] {
            result[keyPath: keyPath].center = base[keyPath: keyPath].center
            result[keyPath: keyPath].endRadius = base[keyPath: keyPath].endRadius
            result[keyPath: keyPath].scaleX = base[keyPath: keyPath].scaleX
            result[keyPath: keyPath].scaleY = base[keyPath: keyPath].scaleY
        }
        result.height = base.height
        result.washClearStop = base.washClearStop
        return result
    }
}
