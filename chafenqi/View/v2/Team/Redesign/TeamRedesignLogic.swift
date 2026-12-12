//
//  TeamRedesignLogic.swift
//  chafenqi
//
//  Pure logic for the team redesign. Time and time zone are always injected.
//  `mode` follows the app convention: 0 = chunithm, 1 = maimai.
//

import Foundation

private let secondsPerDay = 86_400

private func date(_ timestamp: Int) -> Date {
    Date(timeIntervalSince1970: TimeInterval(timestamp))
}

/// Whole days between a unix timestamp and `now`, never negative.
private func wholeDays(since timestamp: Int, now: Date) -> Int {
    max(0, Int(now.timeIntervalSince1970) - timestamp) / secondsPerDay
}

private func relativeDaysText(since timestamp: Int, now: Date) -> String {
    guard timestamp > 0 else { return "—" }
    let days = wholeDays(since: timestamp, now: now)
    return days == 0 ? "今天" : "\(days) 天前"
}

// MARK: - Member sort (T6)

enum TeamMemberSort: String, CaseIterable, Identifiable {
    case contribution, rating, joinDate, recentPlay

    var id: String { rawValue }

    var title: String {
        switch self {
        case .contribution: "贡献积分"
        case .rating: "Rating"
        case .joinDate: "加入时间"
        case .recentPlay: "最近游玩"
        }
    }

    /// Unit shown after the value on the right of a member row.
    var unit: String {
        switch self {
        case .contribution: "分"
        case .rating: ""
        case .joinDate, .recentPlay: ""
        }
    }

    /// Rating is a string: integer for maimai, decimal for chunithm. Unparsable sorts last.
    static func ratingValue(_ text: String, mode: Int) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        if mode == 1 { return Int(trimmed).map(Double.init) }
        return Double(trimmed)
    }

    /// Stable: equal values fall back to `userId`.
    func sorted(_ members: [TeamMember], mode: Int) -> [TeamMember] {
        members.sorted { a, b in
            switch self {
            case .contribution:
                if a.activityPoints != b.activityPoints { return a.activityPoints > b.activityPoints }
            case .rating:
                let ra = Self.ratingValue(a.rating, mode: mode)
                let rb = Self.ratingValue(b.rating, mode: mode)
                switch (ra, rb) {
                case let (x?, y?): if x != y { return x > y }
                case (nil, .some): return false
                case (.some, nil): return true
                case (nil, nil): break
                }
            case .joinDate:
                if a.joinAt != b.joinAt { return a.joinAt < b.joinAt }
            case .recentPlay:
                if a.lastActivityAt != b.lastActivityAt { return a.lastActivityAt > b.lastActivityAt }
            }
            return a.userId < b.userId
        }
    }

    func valueText(for member: TeamMember, mode: Int, now: Date) -> String {
        switch self {
        case .contribution: "\(member.activityPoints)"
        case .rating: member.rating
        case .joinDate: "\(wholeDays(since: member.joinAt, now: now)) 天"
        case .recentPlay: relativeDaysText(since: member.lastActivityAt, now: now)
        }
    }
}

// MARK: - Manage sort (T12)

enum TeamManageSort: String, CaseIterable, Identifiable {
    case joinDate, recentActive, longestInactive

    var id: String { rawValue }

    var title: String {
        switch self {
        case .joinDate: "加入时间"
        case .recentActive: "最近活跃"
        case .longestInactive: "最久未活跃"
        }
    }

    /// The leader is always first.
    func sorted(_ members: [TeamMember], leaderUserId: Int) -> [TeamMember] {
        members.sorted { a, b in
            if (a.userId == leaderUserId) != (b.userId == leaderUserId) { return a.userId == leaderUserId }
            switch self {
            case .joinDate:
                if a.joinAt != b.joinAt { return a.joinAt < b.joinAt }
            case .recentActive:
                if a.lastActivityAt != b.lastActivityAt { return a.lastActivityAt > b.lastActivityAt }
            case .longestInactive:
                if a.lastActivityAt != b.lastActivityAt { return a.lastActivityAt < b.lastActivityAt }
            }
            return a.userId < b.userId
        }
    }

    func subtitle(for member: TeamMember, now: Date) -> String {
        switch self {
        case .joinDate:
            return member.trophy
        case .recentActive, .longestInactive:
            return "最近游玩 \(relativeDaysText(since: member.lastActivityAt, now: now)) · 共游玩 \(member.playCount) 次"
        }
    }
}

// MARK: - Card (T4 / T6 sheet)

enum TeamCardLogic {
    static let avatarLimit = 5

    /// Leader first, the rest by contribution; at most 5 shown, the remainder becomes "+N".
    static func avatarRow(members: [TeamMember], leaderUserId: Int) -> (shown: [TeamMember], overflow: Int) {
        let leader = members.filter { $0.userId == leaderUserId }
        let rest = members.filter { $0.userId != leaderUserId }.sorted {
            $0.activityPoints != $1.activityPoints ? $0.activityPoints > $1.activityPoints : $0.userId < $1.userId
        }
        let shown = Array((leader + rest).prefix(avatarLimit))
        return (shown, members.count - shown.count)
    }

    enum RankDisplay: Equatable {
        case ranked(Int)
        /// In the list but without points this month; same wording as the leaderboard row.
        case notParticipating
        /// Not in the list (not loaded yet).
        case unknown
    }

    /// This month's rank, computed by `TeamLeaderboardLogic` so the card, the leaderboard and
    /// VoiceOver always agree (positive points only, ties broken by team id).
    static func rankDisplay(of teamId: Int, in teams: [TeamBasicInfo]) -> RankDisplay {
        rankDisplay(of: teamId, entries: TeamLeaderboardLogic.entries(teams, scope: .thisMonth))
    }

    /// Same as `rankDisplay(of:in:)` for entries that are already sorted (`TeamListSnapshot.thisMonth`).
    static func rankDisplay(of teamId: Int, entries: [TeamLeaderboardLogic.Entry]) -> RankDisplay {
        guard entries.contains(where: { $0.team.id == teamId }) else { return .unknown }
        guard let rank = TeamLeaderboardLogic.standing(of: teamId, in: entries).rank else { return .notParticipating }
        return .ranked(rank)
    }

    static func rankText(_ display: RankDisplay) -> String {
        switch display {
        case .ranked(let rank): "#\(rank)"
        case .notParticipating: "未参加"
        case .unknown: "–"
        }
    }

    static func rankAccessibilityLabel(_ display: RankDisplay) -> String {
        switch display {
        case .ranked(let rank): "团队排名第 \(rank)，查看团队排行榜"
        case .notParticipating: "团队本月未参加，查看团队排行榜"
        case .unknown: "团队暂无排名，查看团队排行榜"
        }
    }

    struct Contribution: Equatable {
        let rank: Int
        let share: Double
    }

    static func contribution(of userId: Int, in members: [TeamMember]) -> Contribution? {
        guard let me = members.first(where: { $0.userId == userId }) else { return nil }
        let ordered = TeamMemberSort.contribution.sorted(members, mode: 1)
        let rank = (ordered.firstIndex { $0.userId == userId } ?? 0) + 1
        let total = members.reduce(0) { $0 + $1.activityPoints }
        return Contribution(rank: rank, share: total > 0 ? Double(me.activityPoints) / Double(total) : 0)
    }
}

// MARK: - Lock dates (T10 / T11)

extension TeamBasicInfo {
    /// nil when the name was never modified (not locked).
    var nameUnlockDate: Date? {
        nameLastModifiedAt > 0 ? date(nameLastModifiedAt + 30 * secondsPerDay) : nil
    }

    var courseUnlockDate: Date? {
        courseLastModifiedAt > 0 ? date(courseLastModifiedAt + 7 * secondsPerDay) : nil
    }
}

enum TeamLock {
    /// Rounded up; 0 when unlocked or expired.
    static func daysLeft(until unlock: Date?, now: Date) -> Int {
        guard let unlock else { return 0 }
        let seconds = unlock.timeIntervalSince(now)
        guard seconds > 0 else { return 0 }
        return Int((seconds / Double(secondsPerDay)).rounded(.up))
    }
}

// MARK: - Course (T8 / T11)

enum TeamCourseLogic {
    static func penaltyLabels(mode: Int, info: TeamBasicInfo) -> [String] {
        let names = mode == 1 ? ["GREAT", "GOOD", "MISS"] : ["JUSTICE", "ATTACK", "MISS"]
        let values = [info.coursePrimaryErrorPenalty, info.courseSecondaryErrorPenalty, info.courseTertiaryErrorPenalty]
        return zip(names, values).map { "\($0) −\($1)" }
    }

    /// `-1` and `0` both mean unlimited.
    static func healthText(_ health: Int) -> String {
        health <= 0 ? "无限制" : "\(health)"
    }

    static func ranking(_ records: [TeamCourseRecord]) -> [TeamCourseRecord] {
        records.sorted {
            $0.rawScore() != $1.rawScore() ? $0.rawScore() > $1.rawScore() : $0.userId < $1.userId
        }
    }

    enum Standing: Equatable {
        case notChallenged
        /// `gapToPrevious` is nil for first place.
        case ranked(rank: Int, gapToPrevious: Double?)
    }

    static func standing(of userId: Int, in records: [TeamCourseRecord]) -> Standing {
        standing(of: userId, ranking: ranking(records))
    }

    /// Same as `standing(of:in:)` for records that are already ranked (`TeamCurrentSnapshot.courseRanking`).
    static func standing(of userId: Int, ranking ordered: [TeamCourseRecord]) -> Standing {
        guard let index = ordered.firstIndex(where: { $0.userId == userId }) else { return .notChallenged }
        let gap = index == 0 ? nil : ordered[index - 1].rawScore() - ordered[index].rawScore()
        return .ranked(rank: index + 1, gapToPrevious: gap)
    }

    /// The floating "my result" bar shows only on the course tab, for a ranked user whose own row
    /// is not completely on screen (an unchallenged user has no result to show).
    static func showsDock(isCourseTab: Bool, hasCourse: Bool, standing: Standing, mineFullyVisible: Bool) -> Bool {
        guard isCourseTab, hasCourse, case .ranked = standing else { return false }
        return !mineFullyVisible
    }

    /// maimai: achievement-rate difference with 4 decimals; chunithm: integer score difference.
    static func gapText(_ gap: Double, mode: Int) -> String {
        mode == 1 ? String(format: "%.4f%%", gap) : String(Int(gap.rounded()))
    }

    static func passRate(_ records: [TeamCourseRecord]) -> (passed: Int, challenged: Int, ratio: Double) {
        let passed = records.filter(\.cleared).count
        let total = records.count
        return (passed, total, total > 0 ? Double(passed) / Double(total) : 0)
    }
}

// MARK: - Team leaderboard (T14)

enum TeamLeaderboardScope: String, CaseIterable, Identifiable {
    case thisMonth, lastMonth

    var id: String { rawValue }
    var title: String { self == .thisMonth ? "本月" : "上月" }

    func points(of team: TeamBasicInfo) -> Int {
        self == .thisMonth ? team.currentActivityPoints : team.lastMonthActivityPoints
    }
}

enum TeamLeaderboardLogic {
    struct Entry {
        let team: TeamBasicInfo
        let points: Int
        /// nil for teams without points ("–", not medal-eligible).
        let rank: Int?
        var participated: Bool { rank != nil }
    }

    struct Standing: Equatable {
        let rank: Int?
        let gapToPrevious: Int?
    }

    static func entries(_ teams: [TeamBasicInfo], scope: TeamLeaderboardScope) -> [Entry] {
        let ordered = teams.sorted {
            let a = scope.points(of: $0), b = scope.points(of: $1)
            return a != b ? a > b : $0.id < $1.id
        }
        var rank = 0
        return ordered.map { team in
            let points = scope.points(of: team)
            if points > 0 { rank += 1 }
            return Entry(team: team, points: points, rank: points > 0 ? rank : nil)
        }
    }

    static func standing(of teamId: Int, in entries: [Entry]) -> Standing {
        guard let index = entries.firstIndex(where: { $0.team.id == teamId }),
              let rank = entries[index].rank else {
            return Standing(rank: nil, gapToPrevious: nil)
        }
        let gap = index == 0 ? nil : entries[index - 1].points - entries[index].points
        return Standing(rank: rank, gapToPrevious: gap)
    }
}

/// Course ranking and grouped activities of the joined team, built once when `CFQTeam.current` changes.
/// The activity day titles ("今天" / "昨天") use the `now` captured at build time; they refresh with the next
/// data load, not on every render.
struct TeamCurrentSnapshot {
    let courseRanking: [TeamCourseRecord]
    let activityGroups: [TeamActivityLogic.Group]

    init(_ team: TeamInfo = .empty, now: Date = .now, timeZone: TimeZone = .current) {
        courseRanking = TeamCourseLogic.ranking(team.courseRecords)
        activityGroups = TeamActivityLogic.groups(team.activities, members: team.members, now: now, timeZone: timeZone)
    }
}

/// Everything derived from the team list that the lobby, the leaderboard and the home card read.
/// Built once when the list changes (`CFQTeam.list`), so scrolling never sorts again.
struct TeamListSnapshot {
    let thisMonth: [TeamLeaderboardLogic.Entry]
    let lastMonth: [TeamLeaderboardLogic.Entry]
    /// Promotable teams, most recently active first.
    let recommended: [TeamBasicInfo]

    init(_ teams: [TeamBasicInfo] = []) {
        thisMonth = TeamLeaderboardLogic.entries(teams, scope: .thisMonth)
        lastMonth = TeamLeaderboardLogic.entries(teams, scope: .lastMonth)
        recommended = teams.filter(\.promotable).sorted { $0.lastActivityAt > $1.lastActivityAt }
    }

    func entries(for scope: TeamLeaderboardScope) -> [TeamLeaderboardLogic.Entry] {
        switch scope {
        case .thisMonth: thisMonth
        case .lastMonth: lastMonth
        }
    }
}

// MARK: - Activities (T7)

enum TeamActivityCategory: String {
    case join, leave, course, pinned, profile, other

    static func classify(_ text: String) -> TeamActivityCategory {
        func has(_ words: String...) -> Bool { words.contains { text.contains($0) } }
        if has("离开", "移出", "退出", "离队") { return .leave }
        if has("组曲") { return .course }
        if has("置顶") { return .pinned }
        if has("加入") { return .join }
        if has("修改", "设置为") { return .profile }
        return .other
    }
}

enum TeamActivityLogic {
    static let departedAuthorName = "一位已离队成员"

    struct Row {
        let activity: TeamActivity
        let category: TeamActivityCategory
        let member: TeamMember?
        let authorName: String
        /// `HH:mm`
        let timeText: String
    }

    struct Group {
        let title: String
        let rows: [Row]
    }

    /// Newest first, grouped by natural day. Authors that left the team are kept with a placeholder name.
    static func groups(_ activities: [TeamActivity], members: [TeamMember], now: Date, timeZone: TimeZone) -> [Group] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let today = calendar.startOfDay(for: now)

        let sorted = activities.sorted { $0.timestamp != $1.timestamp ? $0.timestamp > $1.timestamp : $0.id > $1.id }
        var result: [(day: Date, title: String, rows: [Row])] = []
        for activity in sorted {
            let when = date(activity.timestamp)
            let day = calendar.startOfDay(for: when)
            let parts = calendar.dateComponents([.month, .day, .hour, .minute], from: when)
            let member = members.first { $0.userId == activity.userId }
            let row = Row(
                activity: activity,
                category: .classify(activity.activity),
                member: member,
                authorName: member?.nickname ?? departedAuthorName,
                timeText: String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0))
            if let last = result.indices.last, result[last].day == day {
                result[last].rows.append(row)
            } else {
                let diff = calendar.dateComponents([.day], from: day, to: today).day ?? 0
                let title = diff == 0 ? "今天" : diff == 1 ? "昨天" : "\(parts.month ?? 0)月\(parts.day ?? 0)日"
                result.append((day, title, [row]))
            }
        }
        return result.map { Group(title: $0.title, rows: $0.rows) }
    }
}

// MARK: - Team code (T2)

/// Uppercases, keeps only A–Z and 0–9, at most 8 characters.
func sanitizeTeamCode(_ input: String) -> String {
    String(input.uppercased().unicodeScalars.filter {
        ("A"..."Z").contains($0) || ("0"..."9").contains($0)
    }.prefix(8).map(Character.init))
}

/// Next code field value after an edit. While an error is shown, deleting a character clears the whole
/// field (so the user can retype); pasting or typing a longer value is kept.
/// Trade-off: with an error shown, select-all then pasting something shorter is also treated as a backspace and clears.
func nextTeamCode(old: String, new: String, hasError: Bool) -> String {
    if hasError && new.count < old.count { return "" }
    return sanitizeTeamCode(new)
}

// MARK: - Form validation (T3 / T9 / T10 / T2)

enum TeamFormValidation {
    static let nameLimit = 24
    static let styleLimit = 16
    static let remarksLimit = 120
    static let bulletinLimit = 500
    static let applyMessageLimit = CFQTeamServer.applyMessageLimit

    struct Profile: Equatable {
        let nameEmpty: Bool
        let nameOver: Bool
        let styleOver: Bool
        let remarksOver: Bool
        var canSubmit: Bool { !nameEmpty && !nameOver && !styleOver && !remarksOver }
    }

    struct Text: Equatable {
        let count: Int
        let isOver: Bool
        let canSubmit: Bool
    }

    static func profile(name: String, style: String, remarks: String) -> Profile {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return Profile(
            nameEmpty: trimmedName.isEmpty,
            nameOver: trimmedName.count > nameLimit,
            styleOver: style.count > styleLimit,
            remarksOver: remarks.count > remarksLimit)
    }

    /// Required, non-blank, at most 500 characters.
    static func bulletin(_ text: String) -> Text {
        let over = text.count > bulletinLimit
        let blank = text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return Text(count: text.count, isOver: over, canSubmit: !blank && !over)
    }

    /// Optional, at most 60 characters.
    static func applyMessage(_ text: String) -> Text {
        let over = text.count > applyMessageLimit
        return Text(count: text.count, isOver: over, canSubmit: !over)
    }
}
