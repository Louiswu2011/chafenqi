//
//  TeamManageLogic.swift
//  chafenqi
//
//  Pure logic for the leader pages (T10-T13): lock texts, health options, member slots, pending order.
//  Dates and time zones are injected.
//

import Foundation

enum TeamManageLogic {
    /// Selectable course health values; `-1` is unlimited.
    static let healthOptions = [1, 10, 50, 100, 200, -1]

    static let maxMembers = 20

    /// "M月d日"
    static func dayText(_ date: Date, timeZone: TimeZone) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.month, .day], from: date)
        return "\(parts.month ?? 0)月\(parts.day ?? 0)日"
    }

    static func nameLockMessage(unlock: Date, timeZone: TimeZone) -> String {
        "名称 30 天内只能修改一次，\(dayText(unlock, timeZone: timeZone))后可再次修改。"
    }

    static func courseLockTitle(daysLeft: Int) -> String {
        "还需 \(daysLeft) 天才能修改"
    }

    static func courseLockSubtitle(lastModifiedAt: Int, unlock: Date, timeZone: TimeZone) -> String {
        let last = Date(timeIntervalSince1970: TimeInterval(lastModifiedAt))
        return "组曲 7 天内只能修改一次。上次修改于 \(dayText(last, timeZone: timeZone))，"
            + "\(dayText(unlock, timeZone: timeZone))起可再次修改。"
    }

    static func slotsLeft(memberCount: Int) -> Int {
        max(0, maxMembers - memberCount)
    }

    static func slotsText(_ left: Int) -> String {
        left > 0 ? "还可加入 \(left) 人" : "名额已满"
    }

    static func pendingNewestFirst(_ pending: [TeamPendingMember]) -> [TeamPendingMember] {
        pending.sorted { $0.timestamp != $1.timestamp ? $0.timestamp > $1.timestamp : $0.userId < $1.userId }
    }
}
