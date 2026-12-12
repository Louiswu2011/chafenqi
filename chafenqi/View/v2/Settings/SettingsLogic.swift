//
//  SettingsLogic.swift
//  chafenqi
//

import Foundation

/// Pure helpers behind the settings pages, kept free of UI so they can be unit tested.
enum SettingsLogic {
    // MARK: App update

    static func shouldPromptAppUpdate(autoCheck: Bool, installed: Int?, latest: Int?, dismissed: Bool) -> Bool {
        guard autoCheck, !dismissed, let installed, let latest else { return false }
        return latest > installed
    }

    // MARK: Membership

    enum MembershipState: Equatable {
        case active
        case expired
        case never
    }

    static func membershipState(isPremium: Bool, premiumUntil: TimeInterval) -> MembershipState {
        if isPremium { return .active }
        return premiumUntil > 0 ? .expired : .never
    }

    static func membershipSubtitle(
        isPremium: Bool, premiumUntil: TimeInterval, timeZone: TimeZone = .current
    ) -> String {
        let date = Date(timeIntervalSince1970: premiumUntil)
        switch membershipState(isPremium: isPremium, premiumUntil: premiumUntil) {
        case .active: return "订阅有效至 \(chineseDate(date, timeZone: timeZone))"
        case .expired: return "会员已于 \(chineseDate(date, timeZone: timeZone)) 过期"
        case .never: return ""
        }
    }

    /// `YYYY年M月D日`, built from calendar components so no formatter is allocated.
    static func chineseDate(_ date: Date, timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(c.year ?? 0)年\(c.month ?? 0)月\(c.day ?? 0)日"
    }

    // MARK: Masking

    private static let bullet: Character = "•"

    static func maskQQ(_ qq: String) -> String {
        let count = qq.count
        guard count >= 5 else { return qq }
        let head = count >= 8 ? 3 : 2
        let tail = count >= 8 ? 2 : 1
        return String(qq.prefix(head)) + String(repeating: bullet, count: count - head - tail) + String(qq.suffix(tail))
    }

    static func maskToken(_ token: String) -> String {
        guard !token.isEmpty else { return "" }
        guard token.count > 8 else { return "••••" }
        return String(token.prefix(4)) + "••••" + String(token.suffix(4))
    }

    // MARK: Input

    static func normalizeRedeemCode(_ raw: String) -> String {
        String(raw.filter { !$0.isWhitespace }).uppercased()
    }

    enum QQValidation: Equatable {
        case valid
        case empty
        case notNumeric

        var message: String? {
            switch self {
            case .valid: nil
            case .empty: "QQ号不能为空"
            case .notNumeric: "QQ号只能包含数字"
            }
        }
    }

    static func validateQQ(_ input: String) -> QQValidation {
        if input.isEmpty { return .empty }
        return input.allSatisfy({ $0.isASCII && $0.isNumber }) ? .valid : .notNumeric
    }

    // MARK: Song list

    static func songListSubtitle(updatedAt: Date?, timeZone: TimeZone = .current) -> String {
        guard let updatedAt else { return "尚未缓存" }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: updatedAt)
        return String(
            format: "上次更新：%04d-%02d-%02d %02d:%02d",
            c.year ?? 0, c.month ?? 0, c.day ?? 0, c.hour ?? 0, c.minute ?? 0)
    }

    // MARK: Logs

    /// `yyyy-MM-dd HH:mm:ss`，用日历分量拼接，不创建 DateFormatter。
    static func logTimestamp(_ timestamp: TimeInterval, timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let c = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute, .second], from: Date(timeIntervalSince1970: timestamp))
        return String(
            format: "%04d-%02d-%02d %02d:%02d:%02d",
            c.year ?? 0, c.month ?? 0, c.day ?? 0, c.hour ?? 0, c.minute ?? 0, c.second ?? 0)
    }
}
