//
//  TeamLobbyLogic.swift
//  chafenqi
//
//  Pure logic for the landing, lobby and leaderboard screens. Time is always injected.
//

import Foundation
import Observation

// MARK: - Landing route (T1)

/// In-page notice over existing content when the team (membership/details) refresh failed.
enum TeamRefreshNotice: Equatable {
    /// Joined view keeps showing the previous same-game team.
    case staleContent
    /// Lobby: whether the user already joined a team is unknown, so joining/creating must not be offered.
    case statusUnknown
}

enum TeamLandingRoute: Equatable {
    case loading, failed, joined, lobby

    /// Skeleton and failure only replace the screen while nothing is shown yet;
    /// already loaded data stays on screen during a refresh or after a failed refresh.
    static func resolve(isLoading: Bool, loadFailed: Bool, isJoined: Bool, hasData: Bool) -> TeamLandingRoute {
        if !hasData {
            if loadFailed && !isLoading { return .failed }
            if isLoading { return .loading }
        }
        return isJoined ? .joined : .lobby
    }

    static func refreshNotice(route: TeamLandingRoute, isLoading: Bool, teamLoadFailed: Bool, hasData: Bool) -> TeamRefreshNotice? {
        guard hasData, teamLoadFailed, !isLoading else { return nil }
        switch route {
        case .joined: return .staleContent
        case .lobby: return .statusUnknown
        case .loading, .failed: return nil
        }
    }
}

// MARK: - Applying (T2)

enum TeamApplyOutcome: Equatable {
    case applied
    case failure(String)

    /// 2xx applied; 409 "已申请加入该团队" is a duplicate and counts as applied; everything else fails
    /// (an empty error body gets a status fallback, so a bare 401/403 is never read as success).
    static func classify(status: Int, body: String) -> TeamApplyOutcome {
        let text = body.trimmingCharacters(in: .whitespacesAndNewlines)
        if status == 409 && text == "已申请加入该团队" { return .applied }
        switch TeamActionResult.classify(status: status, body: body) {
        case .success: return .applied
        case .failure(let reason): return .failure(reason)
        }
    }
}

/// Identity of the logged-in account for scoping session-local team state.
/// Prefers the server user id; while it is still unknown (0 or -1, e.g. before the profile loads)
/// falls back to the token, which is unique per login. nil means nobody is logged in.
struct TeamAccountID: Hashable {
    private let raw: String

    init?(userId: Int, token: String) {
        if userId > 0 {
            raw = "u\(userId)"
        } else if !token.isEmpty {
            raw = "t\(token)"
        } else {
            return nil
        }
    }
}

/// Teams the current account applied to during this app session (the backend has no "my applications" endpoint).
/// Keys include the account so a different login on the same device never inherits them.
@MainActor
@Observable
final class TeamApplicationTracker {
    static let shared = TeamApplicationTracker()

    private struct Key: Hashable { let account: TeamAccountID; let game: Int; let teamId: Int }
    private var keys: Set<Key> = []

    func hasApplied(account: TeamAccountID?, game: Int, teamId: Int) -> Bool {
        guard let account else { return false }
        return keys.contains(Key(account: account, game: game, teamId: teamId))
    }

    /// No-op when nobody is logged in.
    func markApplied(account: TeamAccountID?, game: Int, teamId: Int) {
        guard let account else { return }
        keys.insert(Key(account: account, game: game, teamId: teamId))
    }

    /// Records a finished application only when the account that submitted it is still the current one.
    /// Returns whether it was recorded; a response arriving after an account switch or logout is dropped.
    @discardableResult
    func recordApplied(submittedBy: TeamAccountID?, current: TeamAccountID?, game: Int, teamId: Int) -> Bool {
        guard let submittedBy, submittedBy == current else { return false }
        markApplied(account: submittedBy, game: game, teamId: teamId)
        return true
    }

    func reset() { keys.removeAll() }
}

enum TeamActiveText {
    /// "1 小时前" style text; nil when the team has never been active.
    static func relative(lastActivityAt: Int, now: Date) -> String? {
        guard lastActivityAt > 0 else { return nil }
        let delta = max(0, Int(now.timeIntervalSince1970) - lastActivityAt)
        if delta < 3600 { return "\(max(1, delta / 60)) 分钟前" }
        if delta < 86_400 { return "\(delta / 3600) 小时前" }
        let days = delta / 86_400
        return days == 1 ? "昨天" : "\(days) 天前"
    }

    /// "1 小时前活跃" for the recommended list.
    static func describe(lastActivityAt: Int, now: Date) -> String {
        relative(lastActivityAt: lastActivityAt, now: now).map { $0 + "活跃" } ?? "暂无活动"
    }
}

extension TeamBasicInfo: Identifiable {}

// MARK: - Season card (T14)

struct TeamSeason: Equatable {
    let title: String
    let rangeText: String
    /// nil once the season is over.
    let daysLeft: Int?
    /// 0...1 share of the month that has passed.
    let progress: Double

    /// Only a running season can have point activities; an ended one shows dates and status only.
    var showsActivityBlock: Bool { daysLeft != nil }

    var subtitle: String {
        if let daysLeft { return "\(rangeText) · 还剩 \(daysLeft) 天" }
        return "\(rangeText) · 已结束"
    }

    static func make(scope: TeamLeaderboardScope, now: Date, calendar: Calendar) -> TeamSeason {
        var anchor = now
        if scope == .lastMonth {
            anchor = calendar.date(byAdding: .month, value: -1, to: calendar.dateInterval(of: .month, for: now)?.start ?? now) ?? now
        }
        let parts = calendar.dateComponents([.year, .month], from: anchor)
        let dayCount = calendar.range(of: .day, in: .month, for: anchor)?.count ?? 30
        let month = parts.month ?? 1
        let mm = String(format: "%02d", month)
        let range = "\(mm)/01 – \(mm)/\(String(format: "%02d", dayCount))"
        let title = "\(parts.year ?? 0) 年 \(month) 月赛季"
        switch scope {
        case .lastMonth:
            return TeamSeason(title: title, rangeText: range, daysLeft: nil, progress: 1)
        case .thisMonth:
            let day = calendar.component(.day, from: now)
            return TeamSeason(
                title: title, rangeText: range, daysLeft: dayCount - day,
                progress: Double(day) / Double(dayCount))
        }
    }
}

// MARK: - Floating "mine" bar

enum TeamFloatingBar {
    /// Typical bar height, used for the bottom inset until the real bar has been measured.
    static let fallbackBarHeight: CGFloat = 68

    /// True when `frame` sits completely between `visibleTop` and `visibleBottom` (2pt tolerance).
    /// An unmeasured (zero-sized) frame or an empty range is never "fully visible".
    static func isRowFullyVisible(_ frame: CGRect, visibleTop: CGFloat, visibleBottom: CGFloat) -> Bool {
        guard frame.height > 0, frame.width > 0, visibleBottom > visibleTop else { return false }
        return frame.minY >= visibleTop - 2 && frame.maxY <= visibleBottom + 2
    }

    /// Same, against optional bounds; `nil` (something not measured yet) means "not visible".
    static func isRowFullyVisible(_ frame: CGRect, in bounds: TeamViewport?) -> Bool {
        guard let bounds else { return false }
        return isRowFullyVisible(frame, visibleTop: bounds.top, visibleBottom: bounds.bottom)
    }

    /// Extra room a row that already counts as visible keeps before the bar comes back. Row frame and viewport
    /// are measured in separate passes while the large title collapses or expands (about 52pt), so for a moment
    /// they disagree by a few points; without this margin the bar and the title toggled each other forever.
    static let stickyMargin: CGFloat = 12

    /// `isRowFullyVisible` with hysteresis: becoming visible needs the row fully inside, staying visible
    /// tolerates `stickyMargin` of overhang. An unmeasured row or missing bounds is never visible.
    static func isRowVisible(_ frame: CGRect, in bounds: TeamViewport?, wasVisible: Bool) -> Bool {
        guard let bounds, frame.height > 0, frame.width > 0, bounds.bottom > bounds.top else { return false }
        let slack = wasVisible ? stickyMargin : 2
        return frame.minY >= bounds.top - slack && frame.maxY <= bounds.bottom + slack
    }

    /// The range a row must lie in to be seen: below the nav bar and the pinned header (if any), above the
    /// floating bar while it is on screen, otherwise above the viewport bottom. `nil` when a needed
    /// measurement is still missing (pinned header of height 0, shown bar of height 0, empty viewport).
    static func visibleBounds(
        viewportTop: CGFloat, viewportBottom: CGFloat, pinnedHeaderHeight: CGFloat?,
        barHeight: CGFloat, barShown: Bool
    ) -> TeamViewport? {
        if let pinnedHeaderHeight, pinnedHeaderHeight <= 0 { return nil }
        if barShown && barHeight <= 0 { return nil }
        let top = viewportTop + (pinnedHeaderHeight ?? 0)
        let bottom = viewportBottom - (barShown ? barHeight : 0)
        guard bottom > top else { return nil }
        return TeamViewport(top: top, bottom: bottom)
    }

    /// Space under the scroll content: the measured bar plus `spacing` while the bar is shown, else `hidden`.
    static func bottomInset(barHeight: CGFloat, barShown: Bool, spacing: CGFloat, hidden: CGFloat) -> CGFloat {
        guard barShown else { return hidden }
        return (barHeight > 0 ? barHeight : fallbackBarHeight) + spacing
    }
}

/// Visible vertical range of a scroll view (below bars, above the home indicator), in global (screen) coordinates.
struct TeamViewport: Equatable {
    var top: CGFloat = 0
    var bottom: CGFloat = 0
}
