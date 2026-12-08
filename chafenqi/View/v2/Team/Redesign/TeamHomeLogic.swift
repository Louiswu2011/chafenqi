//
//  TeamHomeLogic.swift
//  chafenqi
//
//  Pure logic for the team home (T4, T6-T9): menu, text expansion, bulletin permissions and grouping, avatars.
//

import Foundation

enum TeamHomeLogic {
    enum MenuItem: Equatable {
        case manage, pending, help, leave
    }

    /// Leader: manage, pending requests, help. Member: help, leave.
    static func menuItems(isLeader: Bool) -> [MenuItem] {
        isLeader ? [.manage, .pending, .help] : [.help, .leave]
    }

    /// Nicknames of the first three applicants, joined with "、".
    static func pendingSubtitle(_ pending: [TeamPendingMember]) -> String {
        pending.prefix(3).map { $0.nickname.transformingHalfwidthFullwidth() }.joined(separator: "、")
    }

    /// Estimates whether `text` is longer than `lineLimit` lines (about 22 CJK characters per line on a phone).
    static func needsExpansion(_ text: String, lineLimit: Int, charsPerLine: Int = 22) -> Bool {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).reduce(0) { total, paragraph in
            total + max(1, Int((Double(paragraph.count) / Double(charsPerLine)).rounded(.up)))
        }
        return lines > lineLimit
    }

    /// "今天 HH:mm" / "昨天 HH:mm" / "M月d日 HH:mm". `now` and the time zone are injected.
    static func dayTimeText(timestamp: Int, now: Date, timeZone: TimeZone) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let when = Date(timeIntervalSince1970: TimeInterval(timestamp))
        let parts = calendar.dateComponents([.month, .day, .hour, .minute], from: when)
        let time = String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
        let diff = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: when), to: calendar.startOfDay(for: now)).day ?? 0
        switch diff {
        case 0: return "今天 \(time)"
        case 1: return "昨天 \(time)"
        default: return "\(parts.month ?? 0)月\(parts.day ?? 0)日 \(time)"
        }
    }
}

extension TeamMemberSort {
    /// Second line of the right column of a member row.
    func caption(for member: TeamMember, mode: Int) -> String {
        switch self {
        case .contribution: "\(mode == 1 ? "DX Rating" : "Rating") \(member.rating)"
        case .rating: "贡献 \(member.activityPoints)"
        case .joinDate: "加入"
        case .recentPlay: "最近游玩"
        }
    }
}

enum TeamAvatarLogic {
    /// First character of the nickname, uppercased; "?" when empty.
    static func initial(of nickname: String) -> String {
        guard let first = nickname.transformingHalfwidthFullwidth().trimmingCharacters(in: .whitespacesAndNewlines).first else {
            return "?"
        }
        return String(first).uppercased()
    }

    /// Stable palette slot for a user, so a fallback avatar keeps its colour.
    static func paletteIndex(userId: Int, count: Int) -> Int {
        guard count > 0 else { return 0 }
        return ((userId % count) + count) % count
    }
}

enum TeamBulletinLogic {
    enum Action: Equatable {
        case copy, pin, unpin, delete
    }

    /// Only the actions the current user may perform: copy for everyone, pin for the leader, delete for the author or leader.
    static func actions(userId: Int, authorId: Int, leaderUserId: Int, isPinned: Bool) -> [Action] {
        let isLeader = userId == leaderUserId
        var result: [Action] = [.copy]
        if isLeader { result.append(isPinned ? .unpin : .pin) }
        if isLeader || userId == authorId { result.append(.delete) }
        return result
    }

    static func deleteMessage(authorName: String, isOwn: Bool) -> String {
        isOwn ? "删除后无法恢复。" : "将删除 \(authorName) 的留言，删除后无法恢复。"
    }

    struct Post {
        let entry: TeamBulletinBoardEntry
        let member: TeamMember?
        let authorName: String
    }

    struct Layout {
        let pinned: Post?
        let rest: [Post]
    }

    /// Pinned post on its own, the rest newest first. Authors that left keep their posts with a placeholder name.
    static func layout(_ entries: [TeamBulletinBoardEntry], pinnedId: Int?, members: [TeamMember]) -> Layout {
        func post(_ entry: TeamBulletinBoardEntry) -> Post {
            let member = members.first { $0.userId == entry.userId }
            return Post(
                entry: entry, member: member,
                authorName: member?.nickname.transformingHalfwidthFullwidth() ?? TeamActivityLogic.departedAuthorName)
        }
        let sorted = entries.sorted { $0.timestamp != $1.timestamp ? $0.timestamp > $1.timestamp : $0.id > $1.id }
        let pinned = pinnedId.flatMap { id in sorted.first { $0.id == id } }
        return Layout(pinned: pinned.map(post), rest: sorted.filter { $0.id != pinned?.id }.map(post))
    }
}
