//
//  LoginRedesignLogic.swift
//  chafenqi
//
//  Pure validation / classification logic for the redesigned login & register flow.
//

import Foundation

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
        if statusCode == 400 { return .invalidFormat }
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
