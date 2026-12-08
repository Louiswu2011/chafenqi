//
//  TeamHomeLogic.swift
//  chafenqi
//
//  Pure logic for the team home (T4, T6-T9): menu, nav title, bulletin permissions and grouping, avatars.
//

import CoreGraphics
import Foundation
import SwiftUI

enum TeamHomeLogic {
    enum MenuItem: Equatable {
        case copyCode, leaderboard, help, manage, pending, leave
    }

    /// Everyone: copy code, leaderboard, help. Then leader: manage, pending requests; member: leave.
    static func menuItems(isLeader: Bool) -> [MenuItem] {
        let common: [MenuItem] = [.copyCode, .leaderboard, .help]
        return common + (isLeader ? [.manage, .pending] : [.leave])
    }

    /// Opacity of the inline navigation title: 0 while the card title is still below the bar,
    /// 1 once it has scrolled 16pt under it, linear in between (like a collapsing large title).
    static func navTitleOpacity(titleMaxY: CGFloat, barBottom: CGFloat) -> Double {
        let fadeDistance: CGFloat = 16
        let progress = (barBottom - titleMaxY) / fadeDistance
        return Double(min(max(progress, 0), 1))
    }

    /// `navTitleOpacity` in 0.1 steps: the page state is written at most ~10 times per fade, not per frame.
    static func quantizedNavTitleOpacity(titleMaxY: CGFloat, barBottom: CGFloat) -> Double {
        (navTitleOpacity(titleMaxY: titleMaxY, barBottom: barBottom) * 10).rounded() / 10
    }

    /// True once the segmented bar's top edge has reached the navigation bar's bottom edge (0.5pt tolerance),
    /// i.e. while the bar is pinned. An unmeasured bar (height 0) is never pinned.
    static func isSegmentPinned(segmentTop: CGFloat, segmentHeight: CGFloat, barBottom: CGFloat) -> Bool {
        segmentHeight > 0 && segmentTop <= barBottom + 0.5
    }

    /// Nicknames of the first three applicants, joined with "、".
    static func pendingSubtitle(_ pending: [TeamPendingMember]) -> String {
        pending.prefix(3).map { $0.nickname.transformingHalfwidthFullwidth() }.joined(separator: "、")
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
    /// nil when the sort order already says it (recent play: the row shows only the relative time).
    func caption(for member: TeamMember, mode: Int) -> String? {
        switch self {
        case .contribution: "\(mode == 1 ? "DX Rating" : "Rating") \(member.rating)"
        case .rating: "贡献 \(member.activityPoints)"
        case .joinDate: "加入"
        case .recentPlay: nil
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

        /// Title of the unpinned group; nil when it is empty (no empty group next to a pinned post).
        var restTitle: String? {
            guard !rest.isEmpty else { return nil }
            return "\(pinned == nil ? "全部留言" : "其他留言") · \(rest.count)"
        }
        /// Only when there are no posts at all.
        var showsEmptyState: Bool { pinned == nil && rest.isEmpty }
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

/// Layout decisions that depend on the content size category or the screen width.
enum TeamLayoutLogic {
    /// Widest the scroll content of the team screens gets; on iPad it is centered at this width.
    static let columnMaxWidth: CGFloat = 680

    /// Song picker difficulty chips: `nil` keeps the adaptive grid, an accessibility size gets one
    /// chip per line so "Re:M / 14" is never split.
    static func difficultyColumnCount(for size: DynamicTypeSize) -> Int? {
        size.isAccessibilitySize ? 1 : nil
    }

    /// Name card: the three KPIs stack vertically instead of sharing one row.
    static func stacksKPIs(for size: DynamicTypeSize) -> Bool { size.isAccessibilitySize }

    /// Member rows: the value block moves below the name instead of sitting at the trailing edge.
    static func stacksRowValue(for size: DynamicTypeSize) -> Bool { size.isAccessibilitySize }
}
