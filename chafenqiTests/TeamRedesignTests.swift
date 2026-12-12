//
//  TeamRedesignTests.swift
//  chafenqiTests
//

import Foundation
import SwiftUI
import Testing
@testable import chafenqi

// MARK: - Fixtures

private let shanghai = TimeZone(secondsFromGMT: 8 * 3600)!
private let day: Int = 86_400

private func ts(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Int {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = shanghai
    let date = cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    return Int(date.timeIntervalSince1970)
}

private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
    Date(timeIntervalSince1970: TimeInterval(ts(y, m, d, h, min)))
}

private func member(
    _ userId: Int, nickname: String? = nil, rating: String = "0", joinAt: Int = 0,
    points: Int = 0, playCount: Int = 0, lastActivityAt: Int = 0, trophy: String = ""
) -> TeamMember {
    TeamMember(
        id: userId, userId: userId, nickname: nickname ?? "u\(userId)", avatar: "", trophy: trophy,
        rating: rating, joinAt: joinAt, activityPoints: points, playCount: playCount,
        lastActivityAt: lastActivityAt)
}

private func team(
    id: Int, current: Int = 0, last: Int = 0, nameModified: Int = 0, courseModified: Int = 0,
    penalties: (Int, Int, Int) = (0, 0, 0), code: String = ""
) -> TeamBasicInfo {
    TeamBasicInfo(
        id: id, displayName: "t\(id)", nameLastModifiedAt: nameModified, teamCode: code, leaderUserId: 0,
        style: "", remarks: "", promotable: false, lastMonthActivityPoints: last,
        currentActivityPoints: current, courseName: "", courseTrack1: "", courseTrack2: "",
        courseTrack3: "", courseHealth: 0, coursePrimaryErrorPenalty: penalties.0,
        courseSecondaryErrorPenalty: penalties.1, courseTertiaryErrorPenalty: penalties.2,
        courseLastModifiedAt: courseModified, pinnedMessageId: nil, createdAt: 0, lastActivityAt: 0)
}

private func record(_ userId: Int, scores: [String], cleared: Bool = true) -> TeamCourseRecord {
    TeamCourseRecord(
        id: userId, timestamp: 0, userId: userId,
        trackRecords: scores.map { .init(score: $0, damage: 0) }, cleared: cleared)
}

private func activity(_ id: Int, _ time: Int, userId: Int, _ text: String) -> TeamActivity {
    TeamActivity(id: id, timestamp: time, userId: userId, activity: text)
}

private func bulletin(_ id: Int, _ time: Int, userId: Int, _ content: String = "hi") -> TeamBulletinBoardEntry {
    TeamBulletinBoardEntry(id: id, timestamp: time, userId: userId, content: content)
}

private func pending(_ userId: Int, _ nickname: String) -> TeamPendingMember {
    TeamPendingMember(
        id: userId, userId: userId, nickname: nickname, avatar: "", trophy: "", rating: "0",
        timestamp: 0, status: "pending", message: "")
}

/// Namespace so `-only-testing:chafenqiTests/TeamRedesignTests` selects every suite below.
@Suite enum TeamRedesignTests {}

extension TeamRedesignTests {
// MARK: - 1. apply message body

struct TeamApplyMessageTests {
    @Test func trimsWhitespace() {
        #expect(CFQTeamServer.applyMessageBody("  hi  ") == Data("hi".utf8))
    }

    @Test func truncatesTo60Characters() {
        let body = CFQTeamServer.applyMessageBody(String(repeating: "字", count: 61))
        #expect(String(decoding: body, as: UTF8.self) == String(repeating: "字", count: 60))
    }

    @Test func emptyMessageGivesEmptyData() {
        #expect(CFQTeamServer.applyMessageBody("   ").isEmpty)
    }
}

// MARK: - 2. load failure

private struct FlakyError: Error {}

private actor FailSwitch {
    var shouldFail = true
    func set(_ value: Bool) { shouldFail = value }
}

private struct FlakyFetcher: CFQTeamFetching {
    let toggle: FailSwitch

    func fetchCurrentTeam(token: String, mode: Int) async -> Int? { 1 }
    func fetchTeamInfo(token: String, mode: Int, teamId: Int) async -> TeamInfo? { nil }
    func fetchAllTeams(token: String, mode: Int) async -> [TeamBasicInfo] { [] }

    func loadCurrentTeam(token: String, mode: Int) async throws -> Int? {
        if await toggle.shouldFail { throw FlakyError() }
        return 1
    }
    func loadTeamInfo(token: String, mode: Int, teamId: Int) async throws -> TeamInfo {
        TeamInfo(
            info: team(id: teamId), members: [], pendingMembers: [], activities: [],
            bulletinBoard: [], courseRecords: [])
    }
    func loadAllTeams(token: String, mode: Int) async throws -> [TeamBasicInfo] {
        [team(id: 1, current: 3)]
    }
}

@MainActor
struct TeamLoadFailureTests {
    @Test func throwingFetcherSetsLoadFailed() async {
        let toggle = FailSwitch()
        let model = CFQTeam(fetcher: FlakyFetcher(toggle: toggle))
        await model.refresh(token: "t", mode: 0).value
        #expect(model.loadFailed)
        #expect(!model.isLoading)
    }

    @Test func retrySuccessClearsLoadFailedAndKeepsDataOnFailure() async {
        let toggle = FailSwitch()
        let model = CFQTeam(fetcher: FlakyFetcher(toggle: toggle))
        await model.refresh(token: "t", mode: 0).value
        #expect(model.loadFailed)

        await toggle.set(false)
        await model.refresh(token: "t", mode: 0).value
        #expect(!model.loadFailed)
        #expect(model.currentTeamId == 1)
        #expect(model.list.count == 1)

        // A later failure keeps what is already shown.
        await toggle.set(true)
        await model.refresh(token: "t", mode: 0).value
        #expect(model.loadFailed)
        #expect(model.currentTeamId == 1)
        #expect(model.list.count == 1)
    }

    @Test func currentTeamResponseParsing() {
        #expect(CFQTeamServer.parseCurrentTeamId("12") == 12)
        #expect(CFQTeamServer.parseCurrentTeamId("") == nil)
        #expect(CFQTeamServer.parseCurrentTeamId("0") == nil)
        #expect(CFQTeamServer.parseCurrentTeamId("-1") == nil)
        #expect(CFQTeamServer.parseCurrentTeamId(" 7\n") == 7)
    }
}

private struct DissolvedTeamFetcher: CFQTeamFetching {
    let status: Int

    func fetchCurrentTeam(token: String, mode: Int) async -> Int? { 5 }
    func fetchTeamInfo(token: String, mode: Int, teamId: Int) async -> TeamInfo? { nil }
    func fetchAllTeams(token: String, mode: Int) async -> [TeamBasicInfo] { [] }

    func loadCurrentTeam(token: String, mode: Int) async throws -> Int? { 5 }
    func loadTeamInfo(token: String, mode: Int, teamId: Int) async throws -> TeamInfo {
        throw TeamServerError.badStatus(status)
    }
    func loadAllTeams(token: String, mode: Int) async throws -> [TeamBasicInfo] { [team(id: 1, current: 3)] }
}

@MainActor
struct TeamDissolvedTests {
    /// Team id exists but the team info answers 404 (dissolved / removed): not joined, not a failure.
    @Test func teamInfo404MeansNotJoined() async {
        let model = CFQTeam(fetcher: DissolvedTeamFetcher(status: 404))
        await model.refresh(token: "t", mode: 0).value
        #expect(!model.loadFailed)
        #expect(!model.isLoading)
        #expect(model.currentTeamId == nil)
        #expect(model.current.info.displayName.isEmpty)
        #expect(model.list.count == 1)
    }

    @Test func teamInfoOtherStatusStillFails() async {
        let model = CFQTeam(fetcher: DissolvedTeamFetcher(status: 500))
        await model.refresh(token: "t", mode: 0).value
        #expect(model.loadFailed)
    }
}

// MARK: - 3. member sort

struct TeamMemberSortTests {
    let members = [
        member(1, rating: "12000", joinAt: 300, points: 10, lastActivityAt: 50),
        member(2, rating: "13000", joinAt: 100, points: 30, lastActivityAt: 90),
        member(3, rating: "garbage", joinAt: 200, points: 30, lastActivityAt: 70),
        member(4, rating: "11000", joinAt: 200, points: 20, lastActivityAt: 70),
    ]

    @Test func contributionDescendingTieByUserId() {
        #expect(TeamMemberSort.contribution.sorted(members, mode: 1).map(\.userId) == [2, 3, 4, 1])
    }

    @Test func maimaiRatingIsIntegerAndUnparsableLast() {
        #expect(TeamMemberSort.rating.sorted(members, mode: 1).map(\.userId) == [2, 1, 4, 3])
    }

    @Test func chunithmRatingIsDecimal() {
        let list = [
            member(1, rating: "16.9"), member(2, rating: "16.25"),
            member(3, rating: "x"), member(4, rating: "17.01"),
        ]
        #expect(TeamMemberSort.rating.sorted(list, mode: 0).map(\.userId) == [4, 1, 2, 3])
    }

    @Test func joinDateEarliestFirstTieByUserId() {
        #expect(TeamMemberSort.joinDate.sorted(members, mode: 1).map(\.userId) == [2, 3, 4, 1])
    }

    @Test func recentPlayLatestFirst() {
        #expect(TeamMemberSort.recentPlay.sorted(members, mode: 1).map(\.userId) == [2, 3, 4, 1])
    }

    @Test func valueTexts() {
        let now = date(2026, 5, 10, 12)
        let m = member(1, rating: "12345", joinAt: ts(2026, 5, 7, 8), points: 42, lastActivityAt: ts(2026, 5, 10, 9))
        #expect(TeamMemberSort.contribution.valueText(for: m, mode: 1, now: now) == "42")
        #expect(TeamMemberSort.rating.valueText(for: m, mode: 1, now: now) == "12345")
        #expect(TeamMemberSort.joinDate.valueText(for: m, mode: 1, now: now) == "3 天")
        #expect(TeamMemberSort.recentPlay.valueText(for: m, mode: 1, now: now) == "今天")
        #expect(TeamMemberSort.contribution.unit == "分")
    }
}

// MARK: - 4. manage sort

struct TeamManageSortTests {
    let members = [
        member(1, joinAt: 300, playCount: 5, lastActivityAt: 10),
        member(2, joinAt: 100, playCount: 6, lastActivityAt: 30),
        member(3, joinAt: 200, playCount: 7, lastActivityAt: 20),
    ]

    @Test func leaderAlwaysFirst() {
        #expect(TeamManageSort.joinDate.sorted(members, leaderUserId: 1).map(\.userId) == [1, 2, 3])
        #expect(TeamManageSort.recentActive.sorted(members, leaderUserId: 1).map(\.userId) == [1, 2, 3])
        #expect(TeamManageSort.longestInactive.sorted(members, leaderUserId: 3).map(\.userId) == [3, 1, 2])
    }

    @Test func activeSortsDifferFromJoin() {
        #expect(TeamManageSort.recentActive.sorted(members, leaderUserId: 9).map(\.userId) == [2, 3, 1])
        #expect(TeamManageSort.longestInactive.sorted(members, leaderUserId: 9).map(\.userId) == [1, 3, 2])
        #expect(TeamManageSort.joinDate.sorted(members, leaderUserId: 9).map(\.userId) == [2, 3, 1])
    }

    @Test func subtitleSwitchesForActivitySorts() {
        let now = date(2026, 5, 10, 12)
        let m = member(1, playCount: 120, lastActivityAt: ts(2026, 5, 7, 8), trophy: "称号")
        #expect(TeamManageSort.joinDate.subtitle(for: m, now: now) == "称号")
        #expect(TeamManageSort.recentActive.subtitle(for: m, now: now) == "最近游玩 3 天前 · 共游玩 120 次")
        #expect(TeamManageSort.longestInactive.subtitle(for: m, now: now) == "最近游玩 3 天前 · 共游玩 120 次")
    }
}

// MARK: - 5. card

struct TeamCardLogicTests {
    @Test func avatarRowLeaderFirstThenPointsMax5WithOverflow() {
        let members = [
            member(1, points: 5), member(2, points: 50), member(3, points: 40), member(4, points: 30),
            member(5, points: 20), member(6, points: 10), member(7, points: 1),
        ]
        let row = TeamCardLogic.avatarRow(members: members, leaderUserId: 1)
        #expect(row.shown.map(\.userId) == [1, 2, 3, 4, 5])
        #expect(row.overflow == 2)
    }

    @Test func avatarRowSmallTeamHasNoOverflow() {
        let row = TeamCardLogic.avatarRow(members: [member(1), member(2, points: 3)], leaderUserId: 1)
        #expect(row.shown.map(\.userId) == [1, 2])
        #expect(row.overflow == 0)
    }

    @Test func teamRank() {
        let teams = [team(id: 5, current: 10), team(id: 3, current: 30), team(id: 9, current: 20)]
        #expect(TeamCardLogic.rankDisplay(of: 3, in: teams) == .ranked(1))
        #expect(TeamCardLogic.rankDisplay(of: 9, in: teams) == .ranked(2))
        #expect(TeamCardLogic.rankDisplay(of: 77, in: teams) == .unknown)
    }

    @Test func memberContribution() {
        let members = [member(1, points: 30), member(2, points: 10), member(3, points: 60)]
        let c = TeamCardLogic.contribution(of: 1, in: members)
        #expect(c?.rank == 2)
        #expect(c?.share == 0.3)
        #expect(TeamCardLogic.contribution(of: 99, in: members) == nil)
    }

    @Test func contributionShareIsZeroWhenTotalZero() {
        let c = TeamCardLogic.contribution(of: 1, in: [member(1), member(2)])
        #expect(c?.share == 0)
        #expect(c?.rank == 1)
    }
}

// MARK: - 6. lock dates

struct TeamLockTests {
    @Test func unlockDates() {
        let info = team(id: 1, nameModified: 1_000_000, courseModified: 2_000_000)
        #expect(info.nameUnlockDate == Date(timeIntervalSince1970: TimeInterval(1_000_000 + 30 * day)))
        #expect(info.courseUnlockDate == Date(timeIntervalSince1970: TimeInterval(2_000_000 + 7 * day)))
    }

    @Test func zeroTimestampMeansUnlocked() {
        let info = team(id: 1)
        #expect(info.nameUnlockDate == nil)
        #expect(info.courseUnlockDate == nil)
        #expect(TeamLock.daysLeft(until: info.nameUnlockDate, now: Date()) == 0)
    }

    @Test func daysLeftRoundsUpAndClampsToZero() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        #expect(TeamLock.daysLeft(until: now.addingTimeInterval(1), now: now) == 1)
        #expect(TeamLock.daysLeft(until: now.addingTimeInterval(Double(day)), now: now) == 1)
        #expect(TeamLock.daysLeft(until: now.addingTimeInterval(Double(day) + 1), now: now) == 2)
        #expect(TeamLock.daysLeft(until: now.addingTimeInterval(-5), now: now) == 0)
    }
}

// MARK: - 7. course

struct TeamCourseLogicTests {
    @Test func penaltyLabels() {
        let info = team(id: 1, penalties: (2, 3, 5))
        #expect(TeamCourseLogic.penaltyLabels(mode: 1, info: info) == ["GREAT −2", "GOOD −3", "MISS −5"])
        #expect(TeamCourseLogic.penaltyLabels(mode: 0, info: info) == ["JUSTICE −2", "ATTACK −3", "MISS −5"])
    }

    @Test func healthText() {
        #expect(TeamCourseLogic.healthText(-1) == "无限制")
        #expect(TeamCourseLogic.healthText(0) == "无限制")
        #expect(TeamCourseLogic.healthText(200) == "200")
    }

    @Test func rankingAndGapMaimai() {
        let records = [
            record(1, scores: ["100.5000%", "100.0000%", "99.0000%"]),
            record(2, scores: ["99.0000%", "99.0000%", "99.0000%"]),
            record(3, scores: ["98.0000%", "98.0000%", "98.0000%"]),
        ]
        #expect(TeamCourseLogic.ranking(records).map(\.userId) == [1, 2, 3])
        let standing = TeamCourseLogic.standing(of: 3, in: records)
        #expect(standing == .ranked(rank: 3, gapToPrevious: 3.0))
        #expect(TeamCourseLogic.gapText(3.0, mode: 1) == "3.0000%")
        #expect(TeamCourseLogic.standing(of: 1, in: records) == .ranked(rank: 1, gapToPrevious: nil))
    }

    @Test func gapChunithmIsInteger() {
        let records = [
            record(1, scores: ["1005000", "1000000", "990000"]),
            record(2, scores: ["1000000", "1000000", "990000"]),
        ]
        #expect(TeamCourseLogic.standing(of: 2, in: records) == .ranked(rank: 2, gapToPrevious: 5000))
        #expect(TeamCourseLogic.gapText(5000, mode: 0) == "5000")
    }

    @Test func notChallenged() {
        #expect(TeamCourseLogic.standing(of: 9, in: [record(1, scores: ["1"])]) == .notChallenged)
        #expect(TeamCourseLogic.standing(of: 9, in: []) == .notChallenged)
    }

    @Test func passRate() {
        let records = [
            record(1, scores: [], cleared: true), record(2, scores: [], cleared: false),
            record(3, scores: [], cleared: true), record(4, scores: [], cleared: true),
        ]
        let rate = TeamCourseLogic.passRate(records)
        #expect(rate.passed == 3)
        #expect(rate.challenged == 4)
        #expect(rate.ratio == 0.75)
        #expect(TeamCourseLogic.passRate([]).ratio == 0)
    }

    @Test(arguments: [
        (true, true, TeamCourseLogic.Standing.notChallenged, false, false),
        (true, true, .notChallenged, true, false),
        (true, true, .ranked(rank: 2, gapToPrevious: 3), false, true),
        (true, true, .ranked(rank: 2, gapToPrevious: 3), true, false),
        (false, true, .ranked(rank: 2, gapToPrevious: 3), false, false),
        (true, false, .ranked(rank: 2, gapToPrevious: 3), false, false),
    ])
    func showsDock(isCourseTab: Bool, hasCourse: Bool, standing: TeamCourseLogic.Standing,
                   mineFullyVisible: Bool, expected: Bool) {
        #expect(TeamCourseLogic.showsDock(
            isCourseTab: isCourseTab, hasCourse: hasCourse, standing: standing,
            mineFullyVisible: mineFullyVisible) == expected)
    }
}

// MARK: - 8. leaderboard

struct TeamLeaderboardLogicTests {
    let teams = [
        team(id: 1, current: 100, last: 0),
        team(id: 2, current: 0, last: 50),
        team(id: 3, current: 300, last: 20),
        team(id: 4, current: 0, last: 0),
        team(id: 5, current: 250, last: 70),
    ]

    @Test func thisMonthOrderAndRanks() {
        let entries = TeamLeaderboardLogic.entries(teams, scope: .thisMonth)
        #expect(entries.map(\.team.id) == [3, 5, 1, 2, 4])
        #expect(entries.map(\.rank) == [1, 2, 3, nil, nil])
        #expect(entries.map(\.participated) == [true, true, true, false, false])
    }

    @Test func lastMonthUsesLastMonthPoints() {
        let entries = TeamLeaderboardLogic.entries(teams, scope: .lastMonth)
        #expect(entries.map(\.team.id) == [5, 2, 3, 1, 4])
        #expect(entries.map(\.rank) == [1, 2, 3, nil, nil])
        #expect(entries.first?.points == 70)
    }

    @Test func standingAndGap() {
        let entries = TeamLeaderboardLogic.entries(teams, scope: .thisMonth)
        #expect(TeamLeaderboardLogic.standing(of: 1, in: entries) == .init(rank: 3, gapToPrevious: 150))
        #expect(TeamLeaderboardLogic.standing(of: 3, in: entries) == .init(rank: 1, gapToPrevious: nil))
        #expect(TeamLeaderboardLogic.standing(of: 2, in: entries) == .init(rank: nil, gapToPrevious: nil))
        #expect(TeamLeaderboardLogic.standing(of: 99, in: entries) == .init(rank: nil, gapToPrevious: nil))
    }
}

// MARK: - 9. activities

struct TeamActivityLogicTests {
    @Test func classification() {
        typealias C = TeamActivityCategory
        #expect(C.classify("加入了团队") == .join)
        #expect(C.classify("将成员 abc 移出了团队") == .leave)
        #expect(C.classify("离开了团队") == .leave)
        #expect(C.classify("更新了组曲") == .course)
        #expect(C.classify("置顶了一条留言") == .pinned)
        #expect(C.classify("修改了团队名称为 X") == .profile)
        #expect(C.classify("将团队设置为 可见") == .profile)
        #expect(C.classify("将队长转让给了 Y") == .other)
    }

    @Test func groupsByDayWithTitlesAndTimes() {
        let now = date(2026, 5, 10, 12)
        let list = [
            activity(1, ts(2026, 5, 10, 9, 5), userId: 1, "加入了团队"),
            activity(2, ts(2026, 5, 9, 23, 59), userId: 1, "更新了组曲"),
            activity(3, ts(2026, 5, 10, 11, 30), userId: 2, "修改了团队名称为 X"),
            activity(4, ts(2026, 5, 3, 8, 0), userId: 1, "加入了团队"),
        ]
        let groups = TeamActivityLogic.groups(list, members: [member(1, nickname: "A"), member(2, nickname: "B")], now: now, timeZone: shanghai)
        #expect(groups.map(\.title) == ["今天", "昨天", "5月3日"])
        #expect(groups[0].rows.map(\.activity.id) == [3, 1])
        #expect(groups[0].rows.map(\.timeText) == ["11:30", "09:05"])
        #expect(groups[1].rows.map(\.timeText) == ["23:59"])
        #expect(groups[0].rows.map(\.authorName) == ["B", "A"])
    }

    /// Regression: the old view skipped entries whose author had already left the team.
    @Test func unknownAuthorIsKeptWithPlaceholderName() {
        let now = date(2026, 5, 10, 12)
        let list = [activity(1, ts(2026, 5, 10, 9), userId: 404, "加入了团队")]
        let groups = TeamActivityLogic.groups(list, members: [member(1)], now: now, timeZone: shanghai)
        #expect(groups.count == 1)
        #expect(groups[0].rows.count == 1)
        #expect(groups[0].rows[0].authorName == "一位已离队成员")
        #expect(groups[0].rows[0].member == nil)
    }

    @Test func dayBoundaryUsesInjectedTimeZone() {
        // 2026-05-09 17:00 UTC is already 05-10 01:00 in Shanghai.
        let now = Date(timeIntervalSince1970: TimeInterval(ts(2026, 5, 10, 1)))
        let list = [activity(1, ts(2026, 5, 10, 0, 30), userId: 1, "加入了团队")]
        let groups = TeamActivityLogic.groups(list, members: [], now: now, timeZone: shanghai)
        #expect(groups.map(\.title) == ["今天"])
    }
}

// MARK: - 10. team code

struct TeamCodeTests {
    @Test(arguments: [
        ("ab12cd34", "AB12CD34"),
        ("AB12-CD34", "AB12CD34"),
        ("  ab 12 ", "AB12"),
        ("ABCDEFGHIJKL", "ABCDEFGH"),
        ("中文abc", "ABC"),
        ("", ""),
    ])
    func sanitize(input: String, expected: String) {
        #expect(sanitizeTeamCode(input) == expected)
    }

    @Test(arguments: [
        ("ABCD1234", "ABCD123", true, ""),
        ("ABCD1234", "ABCD123", false, "ABCD123"),
        ("ABC", "ABCDEFGH", true, "ABCDEFGH"),
        ("ABC", "ab-cd", true, "ABCD"),
        ("ABC", "ab-c1", false, "ABC1"),
    ])
    func nextCode(old: String, new: String, hasError: Bool, expected: String) {
        #expect(nextTeamCode(old: old, new: new, hasError: hasError) == expected)
    }
}

// MARK: - 11. validation

struct TeamFormValidationTests {
    @Test func profileLimits() {
        let ok = TeamFormValidation.profile(name: "名", style: "方针", remarks: "介绍")
        #expect(ok.canSubmit && !ok.nameOver && !ok.styleOver && !ok.remarksOver)

        let over = TeamFormValidation.profile(
            name: String(repeating: "a", count: 25), style: String(repeating: "a", count: 17),
            remarks: String(repeating: "a", count: 121))
        #expect(over.nameOver && over.styleOver && over.remarksOver)
        #expect(!over.canSubmit)
    }

    @Test func profileBoundaryIsInclusive() {
        let edge = TeamFormValidation.profile(
            name: String(repeating: "a", count: 24), style: String(repeating: "a", count: 16),
            remarks: String(repeating: "a", count: 120))
        #expect(edge.canSubmit)
    }

    @Test func blankNameCannotSubmit() {
        let v = TeamFormValidation.profile(name: "   ", style: "", remarks: "")
        #expect(v.nameEmpty)
        #expect(!v.canSubmit)
    }

    @Test func nameIsTrimmedBeforeLimit() {
        let v = TeamFormValidation.profile(name: " " + String(repeating: "a", count: 24) + " ", style: "", remarks: "")
        #expect(!v.nameOver)
        #expect(v.canSubmit)
    }

    @Test func bulletin() {
        #expect(!TeamFormValidation.bulletin("   ").canSubmit)
        #expect(TeamFormValidation.bulletin(String(repeating: "a", count: 500)).canSubmit)
        let over = TeamFormValidation.bulletin(String(repeating: "a", count: 501))
        #expect(over.isOver && !over.canSubmit)
    }

    @Test func applyMessageOptionalButLimited() {
        #expect(TeamFormValidation.applyMessage("").canSubmit)
        #expect(TeamFormValidation.applyMessage(String(repeating: "a", count: 60)).canSubmit)
        #expect(TeamFormValidation.applyMessage(String(repeating: "a", count: 61)).isOver)
    }
}
// MARK: - Batch B: landing, lobby, leaderboard

struct TeamLandingRouteTests {
    @Test func loadingOnlyWithoutData() {
        #expect(TeamLandingRoute.resolve(isLoading: true, loadFailed: false, isJoined: false, hasData: false) == .loading)
        #expect(TeamLandingRoute.resolve(isLoading: true, loadFailed: false, isJoined: false, hasData: true) == .lobby)
        #expect(TeamLandingRoute.resolve(isLoading: true, loadFailed: false, isJoined: true, hasData: true) == .joined)
    }

    @Test func failureOnlyWithoutData() {
        #expect(TeamLandingRoute.resolve(isLoading: false, loadFailed: true, isJoined: false, hasData: false) == .failed)
        #expect(TeamLandingRoute.resolve(isLoading: false, loadFailed: true, isJoined: true, hasData: true) == .joined)
    }

    @Test func idleRoutes() {
        #expect(TeamLandingRoute.resolve(isLoading: false, loadFailed: false, isJoined: false, hasData: false) == .lobby)
        #expect(TeamLandingRoute.resolve(isLoading: false, loadFailed: false, isJoined: true, hasData: true) == .joined)
    }
}

struct TeamApplyOutcomeTests {
    @Test func emptySuccessIsApplied() {
        #expect(TeamApplyOutcome.classify(status: 200, body: "") == .applied)
        #expect(TeamApplyOutcome.classify(status: 200, body: "  \n") == .applied)
    }

    @Test func duplicateApplicationCountsAsApplied() {
        #expect(TeamApplyOutcome.classify(status: 409, body: "已申请加入该团队") == .applied)
    }

    @Test func alreadyJoinedIsFailureWithOriginalText() {
        #expect(TeamApplyOutcome.classify(status: 409, body: "已加入该团队") == .failure("已加入该团队"))
    }

    @Test func otherMessagesAreFailures() {
        #expect(TeamApplyOutcome.classify(status: 400, body: "该团队已达人数上限") == .failure("该团队已达人数上限"))
    }

    @Test(arguments: [401, 403])
    func emptyErrorBodyIsNotSuccess(status: Int) {
        #expect(TeamApplyOutcome.classify(status: status, body: "") == .failure("请求失败（HTTP \(status)）"))
    }

    @MainActor @Test func trackerIsPerGameAndTeam() {
        let tracker = TeamApplicationTracker()
        let a = TeamAccountID(userId: 1, token: "ta")
        #expect(!tracker.hasApplied(account: a, game: 1, teamId: 7))
        tracker.markApplied(account: a, game: 1, teamId: 7)
        #expect(tracker.hasApplied(account: a, game: 1, teamId: 7))
        #expect(!tracker.hasApplied(account: a, game: 0, teamId: 7))
        #expect(!tracker.hasApplied(account: a, game: 1, teamId: 8))
    }

    @MainActor @Test func appliedStateDoesNotLeakToAnotherAccount() {
        let tracker = TeamApplicationTracker()
        let a = TeamAccountID(userId: 1, token: "ta")
        let b = TeamAccountID(userId: 2, token: "tb")
        tracker.markApplied(account: a, game: 1, teamId: 7)
        #expect(!tracker.hasApplied(account: b, game: 1, teamId: 7))
        tracker.markApplied(account: b, game: 1, teamId: 7)
        #expect(tracker.hasApplied(account: b, game: 1, teamId: 7))
    }

    @Test func accountIdFallsBackToTokenWhenUserIdUnknown() {
        #expect(TeamAccountID(userId: 0, token: "x") == TeamAccountID(userId: -1, token: "x"))
        #expect(TeamAccountID(userId: 0, token: "x") != TeamAccountID(userId: 0, token: "y"))
        #expect(TeamAccountID(userId: 5, token: "x") == TeamAccountID(userId: 5, token: "y"))
        #expect(TeamAccountID(userId: 0, token: "") == nil)
    }

    @MainActor @Test func resetClearsEveryAccount() {
        let tracker = TeamApplicationTracker()
        let a = TeamAccountID(userId: 1, token: "ta")
        tracker.markApplied(account: a, game: 1, teamId: 7)
        tracker.reset()
        #expect(!tracker.hasApplied(account: a, game: 1, teamId: 7))
    }

    @MainActor @Test func callbackAfterAccountSwitchRecordsNothing() {
        let tracker = TeamApplicationTracker()
        let a = TeamAccountID(userId: 1, token: "ta")
        let b = TeamAccountID(userId: 2, token: "tb")
        // A submitted, user switched to B before the response arrived.
        let recorded = tracker.recordApplied(submittedBy: a, current: b, game: 1, teamId: 7)
        #expect(!recorded)
        #expect(!tracker.hasApplied(account: a, game: 1, teamId: 7))
        #expect(!tracker.hasApplied(account: b, game: 1, teamId: 7))
        // Logged out entirely.
        #expect(!tracker.recordApplied(submittedBy: a, current: nil, game: 1, teamId: 7))
        // Same account still records.
        #expect(tracker.recordApplied(submittedBy: a, current: a, game: 1, teamId: 7))
        #expect(tracker.hasApplied(account: a, game: 1, teamId: 7))
    }
}

struct TeamActiveTextTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func neverActive() {
        #expect(TeamActiveText.describe(lastActivityAt: 0, now: now) == "暂无活动")
    }

    @Test func relativeBuckets() {
        let t = Int(now.timeIntervalSince1970)
        #expect(TeamActiveText.describe(lastActivityAt: t - 10, now: now) == "1 分钟前活跃")
        #expect(TeamActiveText.describe(lastActivityAt: t - 30 * 60, now: now) == "30 分钟前活跃")
        #expect(TeamActiveText.describe(lastActivityAt: t - 3 * 3600, now: now) == "3 小时前活跃")
        #expect(TeamActiveText.describe(lastActivityAt: t - 30 * 3600, now: now) == "昨天活跃")
        #expect(TeamActiveText.describe(lastActivityAt: t - 5 * 86_400, now: now) == "5 天前活跃")
    }

    @Test func futureTimestampIsTreatedAsJustNow() {
        let t = Int(now.timeIntervalSince1970)
        #expect(TeamActiveText.describe(lastActivityAt: t + 500, now: now) == "1 分钟前活跃")
    }
}

struct TeamSeasonTests {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = shanghai
        return c
    }

    @Test func currentMonth() {
        let s = TeamSeason.make(scope: .thisMonth, now: date(2026, 12, 8, 12), calendar: calendar)
        #expect(s.title == "2026 年 12 月赛季")
        #expect(s.rangeText == "12/01 – 12/31")
        #expect(s.daysLeft == 23)
        #expect(s.subtitle == "12/01 – 12/31 · 还剩 23 天")
        #expect(abs(s.progress - 8.0 / 31.0) < 0.0001)
    }

    @Test func lastMonthIsFinished() {
        let s = TeamSeason.make(scope: .lastMonth, now: date(2026, 12, 8, 12), calendar: calendar)
        #expect(s.title == "2026 年 11 月赛季")
        #expect(s.subtitle == "11/01 – 11/30 · 已结束")
        #expect(s.daysLeft == nil)
        #expect(s.progress == 1)
    }

    @Test func lastMonthCrossesYear() {
        let s = TeamSeason.make(scope: .lastMonth, now: date(2027, 1, 3, 12), calendar: calendar)
        #expect(s.title == "2026 年 12 月赛季")
        #expect(s.rangeText == "12/01 – 12/31")
    }

    @Test func lastDayOfMonthHasZeroDaysLeft() {
        let s = TeamSeason.make(scope: .thisMonth, now: date(2026, 2, 28, 23), calendar: calendar)
        #expect(s.daysLeft == 0)
        #expect(s.rangeText == "02/01 – 02/28")
    }
}

struct TeamSegmentPinTests {
    @Test func belowNavBarIsNotPinned() {
        #expect(!TeamHomeLogic.isSegmentPinned(segmentTop: 320, segmentHeight: 52, barBottom: 97.7))
    }

    @Test func touchingOrPastNavBarIsPinned() {
        #expect(TeamHomeLogic.isSegmentPinned(segmentTop: 97.7, segmentHeight: 52, barBottom: 97.7))
        #expect(TeamHomeLogic.isSegmentPinned(segmentTop: 97.9, segmentHeight: 52, barBottom: 97.7))
        #expect(TeamHomeLogic.isSegmentPinned(segmentTop: 60, segmentHeight: 52, barBottom: 97.7))
    }

    @Test func justUnderNavBarIsNotPinned() {
        #expect(!TeamHomeLogic.isSegmentPinned(segmentTop: 98.5, segmentHeight: 52, barBottom: 97.7))
    }

    @Test func unmeasuredIsNotPinned() {
        #expect(!TeamHomeLogic.isSegmentPinned(segmentTop: 0, segmentHeight: 0, barBottom: 97.7))
    }
}

struct TeamFloatingBarTests {
    @Test func fullyVisibleRowHidesBar() {
        let frame = CGRect(x: 0, y: 200, width: 300, height: 66)
        #expect(TeamFloatingBar.isRowFullyVisible(frame, visibleTop: 100, visibleBottom: 800))
    }

    @Test func rowBelowOrAboveShowsBar() {
        #expect(!TeamFloatingBar.isRowFullyVisible(CGRect(x: 0, y: 790, width: 300, height: 66), visibleTop: 100, visibleBottom: 800))
        #expect(!TeamFloatingBar.isRowFullyVisible(CGRect(x: 0, y: 60, width: 300, height: 66), visibleTop: 100, visibleBottom: 800))
        #expect(!TeamFloatingBar.isRowFullyVisible(CGRect(x: 0, y: -300, width: 300, height: 66), visibleTop: 100, visibleBottom: 800))
    }

    @Test func toleranceOfTwoPoints() {
        #expect(TeamFloatingBar.isRowFullyVisible(CGRect(x: 0, y: 98.5, width: 300, height: 66), visibleTop: 100, visibleBottom: 800))
    }

    // MARK: Task 7 (TR9): real occlusion bounds

    @Test func unmeasuredRowIsNeverFullyVisible() {
        #expect(!TeamFloatingBar.isRowFullyVisible(.zero, visibleTop: 0, visibleBottom: 800))
        #expect(!TeamFloatingBar.isRowFullyVisible(CGRect(x: 0, y: 200, width: 300, height: 0), visibleTop: 0, visibleBottom: 800))
        #expect(!TeamFloatingBar.isRowFullyVisible(CGRect(x: 0, y: 200, width: 0, height: 66), visibleTop: 0, visibleBottom: 800))
    }

    @Test func emptyBoundsNeverContainARow() {
        #expect(!TeamFloatingBar.isRowFullyVisible(CGRect(x: 0, y: 0, width: 300, height: 60), visibleTop: 0, visibleBottom: 0))
    }

    @Test func boundsUsePinnedSegmentBottomAndBarTop() throws {
        let bounds = try #require(TeamFloatingBar.visibleBounds(
            viewportTop: 100, viewportBottom: 800, pinnedHeaderHeight: 60, barHeight: 70, barShown: true))
        #expect(bounds.top == 160)
        #expect(bounds.bottom == 730)
    }

    @Test func hiddenBarLeavesTheViewportBottom() throws {
        let bounds = try #require(TeamFloatingBar.visibleBounds(
            viewportTop: 100, viewportBottom: 800, pinnedHeaderHeight: nil, barHeight: 70, barShown: false))
        #expect(bounds == TeamViewport(top: 100, bottom: 800))
    }

    @Test func unmeasuredPiecesGiveNoBounds() {
        // Pinned header present but not measured yet.
        #expect(TeamFloatingBar.visibleBounds(
            viewportTop: 100, viewportBottom: 800, pinnedHeaderHeight: 0, barHeight: 70, barShown: false) == nil)
        // Bar on screen but its height not measured yet.
        #expect(TeamFloatingBar.visibleBounds(
            viewportTop: 100, viewportBottom: 800, pinnedHeaderHeight: nil, barHeight: 0, barShown: true) == nil)
        // Viewport not laid out yet.
        #expect(TeamFloatingBar.visibleBounds(
            viewportTop: 0, viewportBottom: 0, pinnedHeaderHeight: nil, barHeight: 0, barShown: false) == nil)
    }

    @Test func rowBetweenSegmentAndBarCountsAsVisible() throws {
        let bounds = TeamFloatingBar.visibleBounds(
            viewportTop: 100, viewportBottom: 800, pinnedHeaderHeight: 60, barHeight: 70, barShown: true)
        #expect(TeamFloatingBar.isRowFullyVisible(CGRect(x: 0, y: 200, width: 300, height: 60), in: bounds))
    }

    @Test func rowHalfUnderPinnedSegmentIsNotVisible() {
        let bounds = TeamFloatingBar.visibleBounds(
            viewportTop: 100, viewportBottom: 800, pinnedHeaderHeight: 60, barHeight: 70, barShown: true)
        // Row spans 130...190 while the segment covers up to 160.
        #expect(!TeamFloatingBar.isRowFullyVisible(CGRect(x: 0, y: 130, width: 300, height: 60), in: bounds))
    }

    @Test func rowHalfUnderBarIsNotVisible() {
        let bounds = TeamFloatingBar.visibleBounds(
            viewportTop: 100, viewportBottom: 800, pinnedHeaderHeight: 60, barHeight: 70, barShown: true)
        // Row spans 700...760 while the bar starts at 730.
        #expect(!TeamFloatingBar.isRowFullyVisible(CGRect(x: 0, y: 700, width: 300, height: 60), in: bounds))
    }

    @Test func missingBoundsMeanNotVisible() {
        #expect(!TeamFloatingBar.isRowFullyVisible(CGRect(x: 0, y: 200, width: 300, height: 60), in: nil))
    }

    /// TR9 screenshot: own row y=171-231 under a pinned segment ending near 160, bar top near 757.
    @Test func tr9ScreenshotRowIsVisibleSoBarHides() {
        let bounds = TeamFloatingBar.visibleBounds(
            viewportTop: 102, viewportBottom: 838, pinnedHeaderHeight: 58, barHeight: 81, barShown: true)
        #expect(bounds == TeamViewport(top: 160, bottom: 757))
        #expect(TeamFloatingBar.isRowFullyVisible(CGRect(x: 0, y: 171, width: 402, height: 60), in: bounds))
    }

    /// F4: on a Chunithm leaderboard the large title and the floating bar kept toggling each other. The own
    /// row (66pt, 44.6pt below the scroll top) and the viewport top moved together by one large-title height
    /// (149.67 <-> 97.67), but the two measurements arrived in different passes, so the row was judged
    /// against the other state's top (142.3 vs 149.67) for a moment. A visible row must survive that.
    @Test func staleViewportTopDoesNotFlipVisibleRow() {
        let bounds = TeamViewport(top: 149.67, bottom: 769)
        let row = CGRect(x: 16, y: 142.33, width: 361, height: 66)
        // Strict check flips (this is the measured oscillation) ...
        #expect(!TeamFloatingBar.isRowFullyVisible(row, in: bounds))
        // ... the sticky check keeps a row that was visible visible.
        #expect(TeamFloatingBar.isRowVisible(row, in: bounds, wasVisible: true))
    }

    @Test func hiddenRowNeedsToBeFullyInsideToHideBar() {
        let bounds = TeamViewport(top: 149.67, bottom: 769)
        // Row hangs 7pt over the top: a bar that is showing stays.
        #expect(!TeamFloatingBar.isRowVisible(CGRect(x: 16, y: 142.33, width: 361, height: 66), in: bounds, wasVisible: false))
        #expect(TeamFloatingBar.isRowVisible(CGRect(x: 16, y: 150, width: 361, height: 66), in: bounds, wasVisible: false))
    }

    @Test func visibleRowFarOutsideStillShowsBar() {
        let bounds = TeamViewport(top: 149.67, bottom: 769)
        #expect(!TeamFloatingBar.isRowVisible(CGRect(x: 16, y: 100, width: 361, height: 66), in: bounds, wasVisible: true))
        #expect(!TeamFloatingBar.isRowVisible(CGRect(x: 16, y: 760, width: 361, height: 66), in: bounds, wasVisible: true))
        #expect(!TeamFloatingBar.isRowVisible(.zero, in: bounds, wasVisible: true))
        #expect(!TeamFloatingBar.isRowVisible(CGRect(x: 16, y: 200, width: 361, height: 66), in: nil, wasVisible: true))
    }

    /// Replays the measured sequence: the answer may change at most once while the title bounces.
    @Test func measuredTitleBounceSequenceIsStable() {
        let tops: [CGFloat] = [149.67, 97.67, 149.67, 97.67, 149.67]
        var visible = true
        var flips = 0
        for (index, top) in tops.enumerated() {
            let rowY = top + 44.67
            // Row and bounds of the previous state are mixed in on every other step.
            let staleTop = index == 0 ? top : tops[index - 1]
            let next = TeamFloatingBar.isRowVisible(
                CGRect(x: 16, y: rowY, width: 361, height: 66),
                in: TeamViewport(top: staleTop, bottom: 769), wasVisible: visible)
            if next != visible { flips += 1 }
            visible = next
        }
        #expect(flips == 0)
    }

    @Test func bottomInsetFollowsMeasuredBarHeight() {
        #expect(TeamFloatingBar.bottomInset(barHeight: 81, barShown: true, spacing: 28, hidden: 28) == 109)
        #expect(TeamFloatingBar.bottomInset(barHeight: 81, barShown: false, spacing: 28, hidden: 24) == 24)
        // Not measured yet: fall back to a typical bar height instead of collapsing.
        #expect(TeamFloatingBar.bottomInset(barHeight: 0, barShown: true, spacing: 28, hidden: 28) == 28 + TeamFloatingBar.fallbackBarHeight)
    }
}

// MARK: - Batch C: team home

struct TeamMenuLogicTests {
    @Test func leaderMenuHasCommonItemsThenManageAndPending() {
        #expect(TeamHomeLogic.menuItems(isLeader: true) == [.copyCode, .leaderboard, .help, .manage, .pending])
    }

    @Test func memberMenuHasCommonItemsThenLeave() {
        #expect(TeamHomeLogic.menuItems(isLeader: false) == [.copyCode, .leaderboard, .help, .leave])
    }

    @Test func pendingSubtitleListsFirstThreeNames() {
        let list = [pending(1, "a"), pending(2, "b"), pending(3, "c"), pending(4, "d")]
        #expect(TeamHomeLogic.pendingSubtitle(list) == "a、b、c")
        #expect(TeamHomeLogic.pendingSubtitle([]) == "")
    }
}

struct TeamNavTitleTests {
    @Test func hiddenWhileTitleIsBelowTheBar() {
        #expect(TeamHomeLogic.navTitleOpacity(titleMaxY: 200, barBottom: 100) == 0)
        #expect(TeamHomeLogic.navTitleOpacity(titleMaxY: 100, barBottom: 100) == 0)
    }

    @Test func fullyShownOnceTitleScrolledUnderTheBar() {
        #expect(TeamHomeLogic.navTitleOpacity(titleMaxY: 80, barBottom: 100) == 1)
        #expect(TeamHomeLogic.navTitleOpacity(titleMaxY: -300, barBottom: 100) == 1)
    }

    @Test func fadesLinearlyInBetween() {
        let value = TeamHomeLogic.navTitleOpacity(titleMaxY: 92, barBottom: 100)
        #expect(value > 0 && value < 1)
        #expect(abs(value - 0.5) < 0.0001)
    }

    /// Both values in global coordinates: bar bottom 116pt (iPhone 17 Pro), card title at rest below it.
    @Test func globalCoordinatesAtRestAndScrolled() {
        #expect(TeamHomeLogic.navTitleOpacity(titleMaxY: 160, barBottom: 116) == 0)
        #expect(TeamHomeLogic.navTitleOpacity(titleMaxY: 90, barBottom: 116) == 1)
    }
}

struct TeamBulletinLogicTests {
    @Test func everyoneCanCopyOnly() {
        let actions = TeamBulletinLogic.actions(userId: 5, authorId: 9, leaderUserId: 1, isPinned: false)
        #expect(actions == [.copy])
    }

    @Test func authorCanDeleteButNotPin() {
        let actions = TeamBulletinLogic.actions(userId: 5, authorId: 5, leaderUserId: 1, isPinned: false)
        #expect(actions == [.copy, .delete])
    }

    @Test func leaderCanPinAndDeleteOthers() {
        #expect(TeamBulletinLogic.actions(userId: 1, authorId: 9, leaderUserId: 1, isPinned: false) == [.copy, .pin, .delete])
    }

    @Test func leaderSeesUnpinOnPinnedPost() {
        #expect(TeamBulletinLogic.actions(userId: 1, authorId: 9, leaderUserId: 1, isPinned: true) == [.copy, .unpin, .delete])
    }

    @Test func deleteMessageNamesAuthorOnlyForOthers() {
        #expect(TeamBulletinLogic.deleteMessage(authorName: "小王", isOwn: true) == "删除后无法恢复。")
        #expect(TeamBulletinLogic.deleteMessage(authorName: "小王", isOwn: false) == "将删除 小王 的留言，删除后无法恢复。")
    }

    @Test func layoutSeparatesPinnedAndSortsRestNewestFirst() {
        let members = [member(1, nickname: "A"), member(2, nickname: "B")]
        let entries = [bulletin(1, 100, userId: 1), bulletin(2, 300, userId: 2), bulletin(3, 200, userId: 1)]
        let layout = TeamBulletinLogic.layout(entries, pinnedId: 3, members: members)
        #expect(layout.pinned?.entry.id == 3)
        #expect(layout.rest.map(\.entry.id) == [2, 1])
    }

    @Test func layoutIgnoresMissingPinnedId() {
        let layout = TeamBulletinLogic.layout([bulletin(1, 100, userId: 1)], pinnedId: 99, members: [member(1)])
        #expect(layout.pinned == nil)
        #expect(layout.rest.count == 1)
    }

    @Test func departedAuthorIsKeptWithPlaceholder() {
        let layout = TeamBulletinLogic.layout([bulletin(1, 100, userId: 42)], pinnedId: nil, members: [member(1)])
        #expect(layout.rest.count == 1)
        #expect(layout.rest[0].authorName == "一位已离队成员")
        #expect(layout.rest[0].member == nil)
    }
}

struct TeamAvatarLogicTests {
    @Test func initialIsFirstCharacter() {
        #expect(TeamAvatarLogic.initial(of: "  小王") == "小")
        #expect(TeamAvatarLogic.initial(of: "abc") == "A")
        #expect(TeamAvatarLogic.initial(of: "") == "?")
    }

    @Test func paletteIndexIsStableAndInRange() {
        for id in [0, 1, 7, 12345, -3] {
            let index = TeamAvatarLogic.paletteIndex(userId: id, count: 8)
            #expect((0..<8).contains(index))
            #expect(index == TeamAvatarLogic.paletteIndex(userId: id, count: 8))
        }
    }
}

struct TeamMemberCaptionTests {
    @Test func captionMatchesSort() {
        let m = member(1, rating: "16.5", points: 80)
        #expect(TeamMemberSort.contribution.caption(for: m, mode: 0) == "Rating 16.5")
        #expect(TeamMemberSort.contribution.caption(for: m, mode: 1) == "DX Rating 16.5")
        #expect(TeamMemberSort.rating.caption(for: m, mode: 0) == "贡献 80")
        #expect(TeamMemberSort.joinDate.caption(for: m, mode: 0) == "加入")
        #expect(TeamMemberSort.recentPlay.caption(for: m, mode: 0) == nil)
    }
}

struct TeamDayTimeTextTests {
    @Test func todayYesterdayAndOlder() {
        let now = date(2026, 12, 8, 15, 0)
        #expect(TeamHomeLogic.dayTimeText(timestamp: ts(2026, 12, 8, 9, 5), now: now, timeZone: shanghai) == "今天 09:05")
        #expect(TeamHomeLogic.dayTimeText(timestamp: ts(2026, 12, 7, 20, 0), now: now, timeZone: shanghai) == "昨天 20:00")
        #expect(TeamHomeLogic.dayTimeText(timestamp: ts(2026, 12, 1, 8, 30), now: now, timeZone: shanghai) == "12月1日 08:30")
    }
}

// MARK: - Batch D: management pages

struct TeamManageTextTests {
    @Test func dayTextIsMonthAndDay() {
        #expect(TeamManageLogic.dayText(date(2027, 1, 5), timeZone: shanghai) == "1月5日")
    }

    @Test func nameLockMessageMentionsUnlockDate() {
        #expect(TeamManageLogic.nameLockMessage(unlock: date(2027, 1, 5), timeZone: shanghai)
                == "名称 30 天内只能修改一次，1月5日后可再次修改。")
    }

    @Test func courseLockSubtitleMentionsBothDates() {
        let modified = ts(2026, 12, 8, 10)
        let unlock = date(2026, 12, 15, 10)
        #expect(TeamManageLogic.courseLockSubtitle(lastModifiedAt: modified, unlock: unlock, timeZone: shanghai)
                == "组曲 7 天内只能修改一次。上次修改于 12月8日，12月15日起可再次修改。")
    }

    @Test func courseLockTitleShowsDaysLeft() {
        #expect(TeamManageLogic.courseLockTitle(daysLeft: 3) == "还需 3 天才能修改")
    }

    @Test func healthOptionsFollowSpec() {
        #expect(TeamManageLogic.healthOptions == [1, 10, 50, 100, 200, -1])
    }

    @Test func slotsLeftNeverNegative() {
        #expect(TeamManageLogic.slotsLeft(memberCount: 18) == 2)
        #expect(TeamManageLogic.slotsLeft(memberCount: 20) == 0)
        #expect(TeamManageLogic.slotsLeft(memberCount: 25) == 0)
        #expect(TeamManageLogic.slotsText(2) == "还可加入 2 人")
        #expect(TeamManageLogic.slotsText(0) == "名额已满")
    }

    @Test func pendingRowsAreNewestFirst() {
        func p(_ id: Int, _ t: Int) -> TeamPendingMember {
            TeamPendingMember(id: id, userId: id, nickname: "", avatar: "", trophy: "", rating: "",
                              timestamp: t, status: "", message: "")
        }
        #expect(TeamManageLogic.pendingNewestFirst([p(1, 10), p(2, 30), p(3, 20)]).map(\.userId) == [2, 3, 1])
    }
}

struct TeamCourseDraftTests {
    private func info(name: String, health: Int = 100, t1: String = "", t2: String = "", t3: String = "") -> TeamBasicInfo {
        TeamBasicInfo(
            id: 1, displayName: "t", nameLastModifiedAt: 0, teamCode: "", leaderUserId: 0, style: "", remarks: "",
            promotable: false, lastMonthActivityPoints: 0, currentActivityPoints: 0, courseName: name,
            courseTrack1: t1, courseTrack2: t2, courseTrack3: t3, courseHealth: health,
            coursePrimaryErrorPenalty: 0, courseSecondaryErrorPenalty: 0, courseTertiaryErrorPenalty: 0,
            courseLastModifiedAt: 0, pinnedMessageId: nil, createdAt: 0, lastActivityAt: 0)
    }

    private let full = [TeamCourseTrack(musicId: 1, levelIndex: 3), TeamCourseTrack(musicId: 2, levelIndex: 3),
                        TeamCourseTrack(musicId: 3, levelIndex: 2)]

    @Test func emptyCourseStartsBlankWithHealth100() {
        let draft = TeamCourseDraft(info: info(name: ""))
        #expect(draft.name == "")
        #expect(draft.health == 100)
        #expect(draft.tracks.allSatisfy { $0 == nil })
        #expect(draft.isFirstSetup)
        #expect(draft.submitTitle == "发布")
    }

    @Test func existingCourseIsLoadedFromInfo() {
        let draft = TeamCourseDraft(info: info(name: "星海", health: -1, t1: "1,3", t2: "2,3", t3: "3,2"))
        #expect(draft.name == "星海")
        #expect(draft.health == -1)
        #expect(draft.tracks.compactMap { $0?.musicId } == [1, 2, 3])
        #expect(!draft.isFirstSetup)
        #expect(draft.submitTitle == "应用更改")
    }

    @Test func zeroHealthFromServerMeansUnlimited() {
        #expect(TeamCourseDraft(info: info(name: "x", health: 0, t1: "1,3", t2: "2,3", t3: "3,2")).health == -1)
    }

    @Test func cannotSubmitWithoutNameOrAllTracks() {
        var draft = TeamCourseDraft(info: info(name: ""))
        #expect(!draft.canSubmit(original: draft, locked: false))
        draft.name = "  "
        draft.tracks = full
        #expect(!draft.canSubmit(original: TeamCourseDraft(info: info(name: "")), locked: false))
        draft.name = "星海"
        draft.tracks[2] = nil
        #expect(!draft.canSubmit(original: TeamCourseDraft(info: info(name: "")), locked: false))
    }

    @Test func firstSetupCanSubmitWhenComplete() {
        var draft = TeamCourseDraft(info: info(name: ""))
        draft.name = "星海"
        draft.tracks = full
        #expect(draft.canSubmit(original: TeamCourseDraft(info: info(name: "")), locked: false))
    }

    @Test func existingCourseNeedsAChangeAndNoLock() {
        let original = TeamCourseDraft(info: info(name: "星海", health: 100, t1: "1,3", t2: "2,3", t3: "3,2"))
        var draft = original
        #expect(!draft.canSubmit(original: original, locked: false))
        draft.health = 50
        #expect(draft.canSubmit(original: original, locked: false))
        #expect(!draft.canSubmit(original: original, locked: true))
    }

    @Test func nameOverLimitCannotSubmit() {
        var draft = TeamCourseDraft(info: info(name: ""))
        draft.name = String(repeating: "a", count: TeamCourseDraft.nameLimit + 1)
        draft.tracks = full
        #expect(!draft.canSubmit(original: TeamCourseDraft(info: info(name: "")), locked: false))
    }

    @Test func payloadKeepsFiveFieldsAndTrimsName() throws {
        var draft = TeamCourseDraft(info: info(name: ""))
        draft.name = "  星海 "
        draft.health = -1
        draft.tracks = full
        let payload = try #require(draft.payload())
        #expect(payload.courseName == "星海")
        #expect(payload.courseHealth == -1)
        #expect(payload.courseTrack1.musicId == 1 && payload.courseTrack1.levelIndex == 3)
        #expect(payload.courseTrack3.musicId == 3 && payload.courseTrack3.levelIndex == 2)
    }

    @Test func incompleteDraftHasNoPayload() {
        #expect(TeamCourseDraft(info: info(name: "")).payload() == nil)
    }
}

struct TeamSongSearchTests {
    private let items = [
        TeamSongPickerItem(musicId: 1, title: "Alice", artist: "Bob", coverURL: nil, options: []),
        TeamSongPickerItem(musicId: 2, title: "光", artist: "Carol", coverURL: nil, options: []),
    ]

    @Test func emptyQueryKeepsEverything() {
        #expect(TeamSongPickerItem.filter(items, query: "  ").count == 2)
    }

    @Test func matchesTitleOrArtistIgnoringCase() {
        #expect(TeamSongPickerItem.filter(items, query: "ALI").map(\.musicId) == [1])
        #expect(TeamSongPickerItem.filter(items, query: "carol").map(\.musicId) == [2])
        #expect(TeamSongPickerItem.filter(items, query: "光").map(\.musicId) == [2])
        #expect(TeamSongPickerItem.filter(items, query: "zzz").isEmpty)
    }
}
}
// MARK: - TR2: action results by HTTP status

private actor RequestLog {
    private(set) var requests: [URLRequest] = []
    func record(_ request: URLRequest) { requests.append(request) }
}

private func stubLoader(
    status: Int, body: String = "", log: RequestLog = RequestLog()
) -> TeamDataLoader {
    { request in
        await log.record(request)
        let response = HTTPURLResponse(
            url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
        return (Data(body.utf8), response)
    }
}

private let offlineLoader: TeamDataLoader = { _ in throw URLError(.notConnectedToInternet) }

extension TeamRedesignTests {
struct TeamActionStatusTests {
    @Test func applySendsUTF8MessageBody() async throws {
        let log = RequestLog()
        let outcome = await CFQTeamServer.applyForTeam(
            authToken: "t", game: 0, teamId: 7, message: "  你好，请通过 ",
            loader: stubLoader(status: 200, log: log))
        #expect(outcome == .applied)
        let request = try #require(await log.requests.first)
        #expect(request.httpMethod == "POST")
        #expect(request.url?.path.hasSuffix("/7/apply") == true)
        let body = try #require(request.httpBody)
        #expect(String(data: body, encoding: .utf8) == "你好，请通过")
    }

    @Test func applyEmpty200Succeeds() async {
        let outcome = await CFQTeamServer.applyForTeam(
            authToken: "t", game: 1, teamId: 7, message: "", loader: stubLoader(status: 200))
        #expect(outcome == .applied)
    }

    @Test func applyDuplicate409IsApplied() async {
        let outcome = await CFQTeamServer.applyForTeam(
            authToken: "t", game: 1, teamId: 7, message: "", loader: stubLoader(status: 409, body: "已申请加入该团队"))
        #expect(outcome == .applied)
    }

    @Test func applyAlreadyJoined409Fails() async {
        let outcome = await CFQTeamServer.applyForTeam(
            authToken: "t", game: 1, teamId: 7, message: "", loader: stubLoader(status: 409, body: "已加入该团队"))
        #expect(outcome == .failure("已加入该团队"))
    }

    @Test(arguments: [401, 403])
    func applyEmptyErrorFailsWithStatus(status: Int) async {
        let outcome = await CFQTeamServer.applyForTeam(
            authToken: "t", game: 1, teamId: 7, message: "x", loader: stubLoader(status: status))
        #expect(outcome == .failure("请求失败（HTTP \(status)）"))
    }

    @Test func applyNetworkErrorFails() async {
        let outcome = await CFQTeamServer.applyForTeam(
            authToken: "t", game: 1, teamId: 7, message: "x", loader: offlineLoader)
        #expect(outcome == .failure("网络连接失败，请稍后重试"))
    }

    @Test func acceptRejectDeleteSucceedOn200() async {
        #expect(await CFQTeamServer.adminAcceptMember(
            authToken: "t", game: 0, teamId: 1, pendingMemberId: 2, loader: stubLoader(status: 200)) == .success)
        #expect(await CFQTeamServer.adminRejectMember(
            authToken: "t", game: 0, teamId: 1, pendingMemberId: 2, loader: stubLoader(status: 200)) == .success)
        #expect(await CFQTeamServer.deleteTeamBulletinBoardEntry(
            authToken: "t", game: 0, teamId: 1, entryId: 3, loader: stubLoader(status: 200)) == .success)
    }

    @Test func acceptRejectDeleteFailOnEmpty401() async {
        let expected = TeamActionResult.failure("请求失败（HTTP 401）")
        #expect(await CFQTeamServer.adminAcceptMember(
            authToken: "t", game: 0, teamId: 1, pendingMemberId: 2, loader: stubLoader(status: 401)) == expected)
        #expect(await CFQTeamServer.adminRejectMember(
            authToken: "t", game: 0, teamId: 1, pendingMemberId: 2, loader: stubLoader(status: 401)) == expected)
        #expect(await CFQTeamServer.deleteTeamBulletinBoardEntry(
            authToken: "t", game: 0, teamId: 1, entryId: 3, loader: stubLoader(status: 401)) == expected)
    }

    @Test func failureUsesBodyTextWhenPresent() async {
        let result = await CFQTeamServer.adminAcceptMember(
            authToken: "t", game: 0, teamId: 1, pendingMemberId: 2,
            loader: stubLoader(status: 400, body: "该团队已达人数上限"))
        #expect(result == .failure("该团队已达人数上限"))
    }

    @Test func pinAndUnpinSucceedOn200() async {
        #expect(await CFQTeamServer.adminSetPinnedMessage(
            authToken: "t", game: 0, teamId: 1, pinnedMessageId: 3, loader: stubLoader(status: 200)) == .success)
        #expect(await CFQTeamServer.adminResetPinnedMessage(
            authToken: "t", game: 0, teamId: 1, loader: stubLoader(status: 200)) == .success)
    }

    @Test func pinAndUnpinFailOnEmpty401() async {
        let expected = TeamActionResult.failure("请求失败（HTTP 401）")
        #expect(await CFQTeamServer.adminSetPinnedMessage(
            authToken: "t", game: 0, teamId: 1, pinnedMessageId: 3, loader: stubLoader(status: 401)) == expected)
        #expect(await CFQTeamServer.adminResetPinnedMessage(
            authToken: "t", game: 0, teamId: 1, loader: stubLoader(status: 401)) == expected)
    }

    @Test func networkErrorFails() async {
        let result = await CFQTeamServer.deleteTeamBulletinBoardEntry(
            authToken: "t", game: 0, teamId: 1, entryId: 3, loader: offlineLoader)
        #expect(result == .failure("网络连接失败，请稍后重试"))
    }
}
}

// MARK: - TR1 per-game isolation

extension TeamRedesignTests {
private static func isolationTeam(id: Int, points: Int = 0) -> TeamBasicInfo {
    TeamBasicInfo(
        id: id, displayName: "team\(id)", nameLastModifiedAt: 0, teamCode: "", leaderUserId: 0,
        style: "", remarks: "", promotable: true, lastMonthActivityPoints: 0,
        currentActivityPoints: points, courseName: "", courseTrack1: "", courseTrack2: "",
        courseTrack3: "", courseHealth: 0, coursePrimaryErrorPenalty: 0,
        courseSecondaryErrorPenalty: 0, courseTertiaryErrorPenalty: 0, courseLastModifiedAt: 0,
        pinnedMessageId: nil, createdAt: 0, lastActivityAt: 0)
}

/// Holds callers until `open()`; waiting is not cancellable, so a cancelled request still finishes late.
@MainActor
private final class IsolationGate {
    private var continuation: CheckedContinuation<Void, Never>?
    private var isOpen = false

    func wait() async {
        if isOpen { return }
        await withCheckedContinuation { continuation = $0 }
    }

    func open() {
        isOpen = true
        continuation?.resume()
        continuation = nil
    }
}

/// Team id is `mode + 1`; each mode lists teams `mode + 1` and `100 + mode`.
/// Failure sets name the modes whose request fails.
private final class IsolationScriptedFetcher: CFQTeamFetching {
    var failMembership: Set<Int> = []
    var failInfo: Set<Int> = []
    var failList: Set<Int> = []
    /// Modes where the user is in no team (membership resolves to nil).
    var noMembership: Set<Int> = []
    var slowMode: Int?
    /// While set, the slow mode's membership request waits here, ignoring cancellation.
    var gate: IsolationGate?

    func fetchCurrentTeam(token: String, mode: Int) async -> Int? { mode + 1 }
    func fetchTeamInfo(token: String, mode: Int, teamId: Int) async -> TeamInfo? { nil }
    func fetchAllTeams(token: String, mode: Int) async -> [TeamBasicInfo] { [] }

    func loadCurrentTeam(token: String, mode: Int) async throws -> Int? {
        if mode == slowMode, let gate { await gate.wait() }
        if failMembership.contains(mode) { throw TeamServerError.badStatus(500) }
        if noMembership.contains(mode) { return nil }
        return mode + 1
    }

    func loadTeamInfo(token: String, mode: Int, teamId: Int) async throws -> TeamInfo {
        if failInfo.contains(mode) { throw TeamServerError.badStatus(500) }
        return TeamInfo(
            info: isolationTeam(id: teamId), members: [], pendingMembers: [], activities: [],
            bulletinBoard: [], courseRecords: [])
    }

    func loadAllTeams(token: String, mode: Int) async throws -> [TeamBasicInfo] {
        if failList.contains(mode) { throw TeamServerError.badStatus(500) }
        return [isolationTeam(id: mode + 1, points: 5), isolationTeam(id: 100 + mode, points: 9)]
    }
}

@MainActor
struct TeamIsolationTests {
    @Test func switchingGameWithFailedDetailsShowsNoOldGameTeam() async {
        let fetcher = IsolationScriptedFetcher()
        let team = CFQTeam(fetcher: fetcher)
        await team.refresh(token: "t", mode: 1).value
        #expect(team.current.info.id == 2)

        fetcher.failInfo = [0]
        await team.refresh(token: "t", mode: 0).value
        #expect(team.currentTeamId == nil)
        #expect(team.current.info.id != 2)
        #expect(team.teamLoadFailed)
        #expect(!team.listLoadFailed)
        #expect(team.loadFailed)
        #expect(team.list.map(\.id) == [1, 100])
    }

    @Test func switchingGameClearsSynchronouslyBeforeAnyAwait() async {
        let fetcher = IsolationScriptedFetcher()
        let team = CFQTeam(fetcher: fetcher)
        await team.refresh(token: "t", mode: 1).value

        let task = team.refresh(token: "t", mode: 0)
        #expect(team.currentTeamId == nil)
        #expect(team.list.isEmpty)
        #expect(team.listSnapshot.thisMonth.isEmpty && team.listSnapshot.recommended.isEmpty)
        #expect(!team.hasData(forMode: 1))
        await task.value
    }

    @Test func listFailureStillShowsNewGameJoinedTeam() async {
        let fetcher = IsolationScriptedFetcher()
        fetcher.failList = [0]
        let team = CFQTeam(fetcher: fetcher)
        await team.refresh(token: "t", mode: 1).value
        await team.refresh(token: "t", mode: 0).value

        #expect(team.currentTeamId == 1)
        #expect(team.current.info.id == 1)
        #expect(team.listLoadFailed)
        #expect(!team.teamLoadFailed)
        #expect(team.loadFailed)
        #expect(team.list.isEmpty)
        #expect(team.hasData(forMode: 0))
    }

    @Test func notJoinedWithListFailureStillHasDataAndRoutesToLobby() async {
        let fetcher = IsolationScriptedFetcher()
        fetcher.noMembership = [0]
        fetcher.failList = [0]
        let team = CFQTeam(fetcher: fetcher)
        await team.refresh(token: "t", mode: 0).value

        #expect(team.currentTeamId == nil)
        #expect(team.listLoadFailed)
        #expect(!team.teamLoadFailed)
        #expect(team.hasData(forMode: 0))
        #expect(TeamLandingRoute.resolve(
            isLoading: team.isLoading, loadFailed: team.loadFailed, isJoined: false,
            hasData: team.hasData(forMode: 0)) == .lobby)
    }

    @Test func membershipFailureAndListFailureHasNoData() async {
        let fetcher = IsolationScriptedFetcher()
        fetcher.failMembership = [0]
        fetcher.failList = [0]
        let team = CFQTeam(fetcher: fetcher)
        await team.refresh(token: "t", mode: 0).value
        #expect(!team.hasData(forMode: 0))
    }

    @Test func membershipResolvedIsClearedOnGameSwitch() async {
        let fetcher = IsolationScriptedFetcher()
        fetcher.noMembership = [0]
        fetcher.failMembership = [1]
        fetcher.failList = [0, 1]
        let team = CFQTeam(fetcher: fetcher)
        await team.refresh(token: "t", mode: 0).value
        #expect(team.hasData(forMode: 0))
        await team.refresh(token: "t", mode: 1).value
        #expect(!team.hasData(forMode: 1))
    }

    @Test func membershipFailureCountsAsTeamFailureButListSucceeds() async {
        let fetcher = IsolationScriptedFetcher()
        fetcher.failMembership = [0]
        let team = CFQTeam(fetcher: fetcher)
        await team.refresh(token: "t", mode: 0).value

        #expect(team.currentTeamId == nil)
        #expect(team.teamLoadFailed)
        #expect(!team.listLoadFailed)
        #expect(team.list.map(\.id) == [1, 100])
    }

    @Test func sameGameFailureKeepsOldDataAndFlagsFailure() async {
        let fetcher = IsolationScriptedFetcher()
        let team = CFQTeam(fetcher: fetcher)
        await team.refresh(token: "t", mode: 1).value
        #expect(!team.loadFailed)

        fetcher.failInfo = [1]
        fetcher.failList = [1]
        await team.refresh(token: "t", mode: 1).value
        #expect(team.currentTeamId == 2)
        #expect(team.current.info.id == 2)
        #expect(team.list.map(\.id) == [2, 101])
        #expect(team.teamLoadFailed)
        #expect(team.listLoadFailed)
        #expect(team.loadFailed)
        #expect(!team.isLoading)
        #expect(team.hasData(forMode: 1))
    }

    @Test func successfulRefreshClearsFailureFlags() async {
        let fetcher = IsolationScriptedFetcher()
        fetcher.failList = [1]
        let team = CFQTeam(fetcher: fetcher)
        await team.refresh(token: "t", mode: 1).value
        #expect(team.listLoadFailed)

        fetcher.failList = []
        await team.refresh(token: "t", mode: 1).value
        #expect(!team.listLoadFailed && !team.teamLoadFailed && !team.loadFailed)
    }

    @Test func supersededRefreshWritesNothing() async {
        let fetcher = IsolationScriptedFetcher()
        let gate = IsolationGate()
        fetcher.slowMode = 0
        fetcher.gate = gate
        let team = CFQTeam(fetcher: fetcher)
        let old = team.refresh(token: "t", mode: 0)
        let new = team.refresh(token: "t", mode: 1)
        await new.value
        #expect(team.current.info.id == 2)

        // The old request only completes now, after the new refresh has written.
        gate.open()
        await old.value
        #expect(team.current.info.id == 2)
        #expect(team.currentTeamId == 2)
        #expect(team.list.map(\.id) == [2, 101])
        #expect(team.hasData(forMode: 1))
        #expect(!team.hasData(forMode: 0))
        #expect(!team.isLoading)
    }

    @Test func lobbyWithFailedMembershipShowsStatusUnknownNotice() {
        // Switched game, membership/details failed, list succeeded: route is .lobby with data.
        #expect(TeamLandingRoute.refreshNotice(route: .lobby, isLoading: false, teamLoadFailed: true, hasData: true) == .statusUnknown)
        #expect(TeamLandingRoute.refreshNotice(route: .joined, isLoading: false, teamLoadFailed: true, hasData: true) == .staleContent)
        #expect(TeamLandingRoute.refreshNotice(route: .lobby, isLoading: false, teamLoadFailed: false, hasData: true) == nil)
        #expect(TeamLandingRoute.refreshNotice(route: .lobby, isLoading: true, teamLoadFailed: true, hasData: true) == nil)
        #expect(TeamLandingRoute.refreshNotice(route: .failed, isLoading: false, teamLoadFailed: true, hasData: false) == nil)
        #expect(TeamLandingRoute.refreshNotice(route: .loading, isLoading: true, teamLoadFailed: false, hasData: false) == nil)
    }
}
}

// MARK: - TR4 / TR10: shared monthly ranking and copy

extension TeamRedesignTests {
    struct TeamRankingConsistencyTests {
        @Test func zeroPointTeamIsNotParticipatingOnCardAndLeaderboard() {
            let teams = [team(id: 1, current: 50), team(id: 2, current: 0), team(id: 3, current: 20)]
            #expect(TeamCardLogic.rankDisplay(of: 2, in: teams) == .notParticipating)
            let entries = TeamLeaderboardLogic.entries(teams, scope: .thisMonth)
            #expect(entries.first { $0.team.id == 2 }?.participated == false)
            #expect(TeamCardLogic.rankText(.notParticipating) == "未参加")
            #expect(TeamCardLogic.rankAccessibilityLabel(.notParticipating) == "团队本月未参加，查看团队排行榜")
        }

        @Test func tiedTeamsRankIdenticallyRegardlessOfInputOrder() throws {
            let a = [team(id: 7, current: 40), team(id: 4, current: 40), team(id: 9, current: 90)]
            let b = Array(a.reversed())
            for teams in [a, b] {
                let entries = TeamLeaderboardLogic.entries(teams, scope: .thisMonth)
                for id in [7, 4, 9] {
                    let board = try #require(TeamLeaderboardLogic.standing(of: id, in: entries).rank)
                    #expect(TeamCardLogic.rankDisplay(of: id, in: teams) == .ranked(board))
                }
            }
            #expect(TeamCardLogic.rankDisplay(of: 4, in: a) == .ranked(2))
            #expect(TeamCardLogic.rankDisplay(of: 7, in: b) == .ranked(3))
        }

        @Test func rankedTextAndLabel() {
            #expect(TeamCardLogic.rankText(.ranked(3)) == "#3")
            #expect(TeamCardLogic.rankText(.unknown) == "–")
            #expect(TeamCardLogic.rankAccessibilityLabel(.ranked(3)) == "团队排名第 3，查看团队排行榜")
            #expect(TeamCardLogic.rankAccessibilityLabel(.unknown) == "团队暂无排名，查看团队排行榜")
        }
    }

    struct TeamBulletinSectionsTests {
        let members = [member(1)]

        @Test func onlyPinnedOmitsEmptyRestGroup() {
            let layout = TeamBulletinLogic.layout([bulletin(1, 100, userId: 1)], pinnedId: 1, members: members)
            #expect(layout.pinned != nil)
            #expect(layout.restTitle == nil)
            #expect(layout.showsEmptyState == false)
        }

        @Test func pinnedPlusOthersTitlesRestGroup() {
            let entries = [bulletin(1, 100, userId: 1), bulletin(2, 200, userId: 1), bulletin(3, 300, userId: 1)]
            let layout = TeamBulletinLogic.layout(entries, pinnedId: 1, members: members)
            #expect(layout.restTitle == "其他留言 · 2")
            #expect(layout.showsEmptyState == false)
        }

        @Test func withoutPinnedTitleIsAllPosts() {
            let entries = [bulletin(1, 100, userId: 1), bulletin(2, 200, userId: 1)]
            let layout = TeamBulletinLogic.layout(entries, pinnedId: nil, members: members)
            #expect(layout.restTitle == "全部留言 · 2")
        }

        @Test func noPostsShowsEmptyState() {
            let layout = TeamBulletinLogic.layout([], pinnedId: nil, members: members)
            #expect(layout.restTitle == nil)
            #expect(layout.showsEmptyState)
        }
    }

    struct TeamSeasonCopyTests {
        let now = date(2026, 5, 10, 12)

        @Test func endedSeasonHasNoActivityBlock() {
            let season = TeamSeason.make(scope: .lastMonth, now: now, calendar: Calendar(identifier: .gregorian))
            #expect(season.showsActivityBlock == false)
            #expect(season.subtitle.hasSuffix("已结束"))
            #expect(!season.subtitle.contains("暂无"))
        }

        @Test func currentSeasonKeepsActivityBlock() {
            let season = TeamSeason.make(scope: .thisMonth, now: now, calendar: Calendar(identifier: .gregorian))
            #expect(season.showsActivityBlock)
        }
    }
}

extension TeamRedesignTests {
    struct HomeTeamRankConsistencyTests {
        private func joined(_ id: Int) -> TeamInfo {
            TeamInfo(
                info: team(id: id, current: 0), members: [member(1)], pendingMembers: [],
                activities: [], bulletinBoard: [], courseRecords: [])
        }

        private func subtitle(_ id: Int, _ teams: [TeamBasicInfo]) -> String? {
            let result = HomeTeamSummary.resolve(isLoading: false, current: joined(id), teams: teams)
            if case .joined(_, let subtitle) = result { return subtitle }
            return nil
        }

        @Test func zeroPointTeamIsNotParticipatingOnHomeAndCard() {
            let teams = [team(id: 1, current: 50), team(id: 2, current: 0)]
            #expect(TeamCardLogic.rankDisplay(of: 2, in: teams) == .notParticipating)
            #expect(subtitle(2, teams) == "本月未参加 · 1 名成员")
        }

        @Test func tiedTeamsMatchCardInEitherInputOrder() {
            let a = [team(id: 7, current: 40), team(id: 4, current: 40), team(id: 9, current: 90)]
            for teams in [a, Array(a.reversed())] {
                for id in [7, 4, 9] {
                    guard case .ranked(let rank) = TeamCardLogic.rankDisplay(of: id, in: teams) else {
                        Issue.record("expected ranked")
                        continue
                    }
                    #expect(subtitle(id, teams) == "本月排名 #\(rank) · 1 名成员")
                }
            }
        }
    }
}

// MARK: - TR6 promotion toggle, TR6 code change, TR7 song catalog

/// Holds each promotion request open until the test completes it, so completion order is controlled.
@MainActor
private final class GatedSender {
    var calls: [Bool] = []
    private var waiters: [CheckedContinuation<Bool, Never>] = []

    func send(_ value: Bool) async -> Bool {
        calls.append(value)
        return await withCheckedContinuation { waiters.append($0) }
    }

    func complete(_ ok: Bool) {
        guard !waiters.isEmpty else {
            Issue.record("no pending request to complete")
            return
        }
        waiters.removeFirst().resume(returning: ok)
    }
}

@MainActor
private func waitUntil(_ condition: () -> Bool) async -> Bool {
    for _ in 0..<2000 {
        if condition() { return true }
        await Task.yield()
    }
    return false
}

@MainActor
private final class ContextBox {
    var value = TeamActionContext(mode: 0, teamId: 1)
    var server = false
}

@MainActor
private func makeToggle(
    gate: GatedSender, box: ContextBox? = nil, confirmed: Bool = false,
    onConfirmed: @escaping () -> Void = {}
) -> TeamPromotionToggleState {
    let box = box ?? ContextBox()
    return TeamPromotionToggleState(
        confirmed: confirmed, context: { box.value }, serverValue: { box.server },
        send: { value, _ in await gate.send(value) }, onConfirmed: onConfirmed)
}

extension TeamRedesignTests {
@MainActor
struct TeamPromotionToggleTests {
    @Test func onThenOffSendsLatestIntentAndEndsOff() async throws {
        let gate = GatedSender()
        let state = makeToggle(gate: gate)
        let first = Task { await state.setDesired(true) }
        try #require(await waitUntil { gate.calls.count == 1 })
        #expect(state.inFlight)

        await state.setDesired(false)           // user flips back while the first is in flight
        #expect(state.desired == false)
        #expect(gate.calls == [true])           // at most one request in flight

        gate.complete(true)                     // slow first request succeeds
        try #require(await waitUntil { gate.calls.count == 2 })
        #expect(gate.calls == [true, false])
        #expect(state.desired == false)
        gate.complete(true)
        await first.value

        #expect(state.confirmed == false)
        #expect(state.desired == false)
        #expect(!state.inFlight)
        #expect(state.failureCount == 0)
    }

    @Test func settingBackToConfirmedValueSendsNothingMore() async throws {
        let gate = GatedSender()
        let state = makeToggle(gate: gate)
        let first = Task { await state.setDesired(true) }
        try #require(await waitUntil { gate.calls.count == 1 })
        await state.setDesired(true)
        gate.complete(true)
        await first.value
        #expect(gate.calls == [true])
        #expect(state.confirmed == true)
    }

    @Test func failureRollsBackToLastConfirmedAndCounts() async throws {
        let gate = GatedSender()
        let state = makeToggle(gate: gate)
        let task = Task { await state.setDesired(true) }
        try #require(await waitUntil { gate.calls.count == 1 })
        gate.complete(false)
        await task.value
        #expect(state.desired == false)
        #expect(state.confirmed == false)
        #expect(state.failureCount == 1)
        #expect(!state.inFlight)
    }

    @Test func serverValueIsIgnoredWhileInFlightAndAppliedAfter() async throws {
        let gate = GatedSender()
        let state = makeToggle(gate: gate)
        let task = Task { await state.setDesired(true) }
        try #require(await waitUntil { gate.calls.count == 1 })
        state.sync(serverValue: false)
        #expect(state.desired == true)
        gate.complete(true)
        await task.value
        state.sync(serverValue: false)
        #expect(state.desired == false)
        #expect(state.confirmed == false)
    }

    @Test func onConfirmedFiresAfterSuccessWithoutAnyView() async throws {
        let gate = GatedSender()
        var fired = 0
        let state = makeToggle(gate: gate, onConfirmed: { fired += 1 })
        let task = Task { await state.setDesired(true) }
        try #require(await waitUntil { gate.calls.count == 1 })
        gate.complete(true)
        await task.value
        #expect(fired == 1)
        #expect(state.successCount == 1)
    }

    @Test func onConfirmedNotFiredOnFailure() async throws {
        let gate = GatedSender()
        var fired = 0
        let state = makeToggle(gate: gate, onConfirmed: { fired += 1 })
        let task = Task { await state.setDesired(true) }
        try #require(await waitUntil { gate.calls.count == 1 })
        gate.complete(false)
        await task.value
        #expect(fired == 0)
    }

    @Test func gameSwitchDuringDrainStopsQueueAndDropsUpdates() async throws {
        let gate = GatedSender()
        let box = ContextBox()
        var fired = 0
        let state = makeToggle(gate: gate, box: box, onConfirmed: { fired += 1 })
        let task = Task { await state.setDesired(true) }
        try #require(await waitUntil { gate.calls.count == 1 })
        await state.setDesired(false)           // a second intent is queued
        box.value = TeamActionContext(mode: 1, teamId: 1)   // user switches game
        box.server = true                       // the other game's team reads as promotable
        gate.complete(true)
        await task.value

        #expect(gate.calls == [true])           // the queued request is not sent to the other game
        #expect(fired == 0)
        #expect(state.successCount == 0)
        #expect(state.confirmed == true)        // re-aligned with the current team's value
        #expect(state.desired == true)
        #expect(!state.inFlight)
    }

    @Test func sendReceivesTheContextCapturedWhenDrainStarted() async throws {
        let box = ContextBox()
        var seen: [TeamActionContext] = []
        let state = TeamPromotionToggleState(
            confirmed: false, context: { box.value }, serverValue: { false },
            send: { _, ctx in seen.append(ctx); return true }, onConfirmed: {})
        await state.setDesired(true)
        #expect(seen == [TeamActionContext(mode: 0, teamId: 1)])
    }
}

@MainActor
struct TeamCodeRotationFlowTests {
    /// Stand-in for the server and the team model.
    @MainActor
    final class World {
        var mode = 0
        var teamId = 1
        var code = "OLD123"
        var teamFailed = false
        var refreshes = 0
        var rotateOK = true
        var codeAfterRefresh = "NEW456"
        var seenDuringRefresh: TeamCodeDisplay?
        var onRequest: () -> Void = {}
    }

    private func run(_ world: World, _ state: TeamCodeRotationState) async -> TeamCodeRotationState.Result {
        await state.rotate(
            context: TeamActionContext(mode: world.mode, teamId: world.teamId),
            currentCode: { world.code },
            currentContext: { TeamActionContext(mode: world.mode, teamId: world.teamId) },
            request: { world.onRequest(); return world.rotateOK },
            refresh: {
                world.refreshes += 1
                world.seenDuringRefresh = state.display(
                    currentCode: world.code, isRefreshing: true, teamLoadFailed: false)
                if !world.teamFailed { world.code = world.codeAfterRefresh }
            })
    }

    @Test func successAndRefreshOkShowsNewCode() async {
        let world = World()
        let state = TeamCodeRotationState()
        #expect(await run(world, state) == .awaitingRead)
        #expect(world.refreshes == 1)
        #expect(state.display(currentCode: world.code, isRefreshing: false, teamLoadFailed: false) == .code("NEW456"))
        #expect(world.seenDuringRefresh == .loading)   // never the old code while refreshing
    }

    @Test func concurrentRefreshReadingNewCodeDuringRequestStillShowsIt() async {
        let world = World()
        // A refresh triggered elsewhere (e.g. a toggle) already read the new code while the request is in flight.
        world.onRequest = { world.code = "NEW456" }
        let state = TeamCodeRotationState()
        #expect(await run(world, state) == .awaitingRead)
        #expect(state.display(currentCode: world.code, isRefreshing: false, teamLoadFailed: false) == .code("NEW456"))
    }

    @Test func successAndTeamRefreshFailureShowsRetryNeverOldCode() async {
        let world = World()
        world.teamFailed = true
        let state = TeamCodeRotationState()
        #expect(await run(world, state) == .awaitingRead)
        let shown = state.display(currentCode: world.code, isRefreshing: false, teamLoadFailed: true)
        #expect(shown == .needsRetry)
        #expect(world.code == "OLD123")
    }

    @Test func gameSwitchedMidRequestSkipsRefreshAndUIUpdate() async {
        let world = World()
        world.onRequest = { world.mode = 1 }
        let state = TeamCodeRotationState()
        #expect(await run(world, state) == .dropped)
        #expect(world.refreshes == 0)
        #expect(state.previousCode == nil)
    }

    @Test func requestFailureKeepsCodeAndSkipsRefresh() async {
        let world = World()
        world.rotateOK = false
        let state = TeamCodeRotationState()
        #expect(await run(world, state) == .failed)
        #expect(world.refreshes == 0)
        #expect(state.display(currentCode: world.code, isRefreshing: false, teamLoadFailed: false) == .code("OLD123"))
    }

    private struct ListOnlyFailureFetcher: CFQTeamFetching {
        func fetchCurrentTeam(token: String, mode: Int) async -> Int? { 1 }
        func fetchTeamInfo(token: String, mode: Int, teamId: Int) async -> TeamInfo? { nil }
        func fetchAllTeams(token: String, mode: Int) async -> [TeamBasicInfo] { [] }
        func loadCurrentTeam(token: String, mode: Int) async throws -> Int? { 1 }
        func loadTeamInfo(token: String, mode: Int, teamId: Int) async throws -> TeamInfo {
            TeamInfo(
                info: team(id: teamId, code: "NEW456"), members: [], pendingMembers: [], activities: [],
                bulletinBoard: [], courseRecords: [])
        }
        func loadAllTeams(token: String, mode: Int) async throws -> [TeamBasicInfo] { throw FlakyError() }
    }

    @Test func listOnlyFailureStillShowsTheNewCode() async {
        let model = CFQTeam(fetcher: ListOnlyFailureFetcher())
        let state = TeamCodeRotationState()
        let world = World()
        _ = await state.rotate(
            context: TeamActionContext(mode: 0, teamId: 1),
            currentCode: { "OLD123" },
            currentContext: { TeamActionContext(mode: 0, teamId: 1) },
            request: { world.rotateOK },
            refresh: { await model.refresh(token: "t", mode: 0).value })
        #expect(model.loadFailed)
        #expect(!model.teamLoadFailed)
        #expect(state.display(for: model) == .code("NEW456"))
    }
}

struct TeamCodeRotationTests {
    @Test func refreshFailureNeverExposesCachedOldCode() {
        let shown = TeamCodeRotation.display(
            currentCode: "OLD123", previousCode: "OLD123", isRefreshing: false, teamLoadFailed: true)
        #expect(shown == .needsRetry)
    }

    @Test func staleCodeWhileRefreshingShowsLoadingNotOldCode() {
        let shown = TeamCodeRotation.display(
            currentCode: "OLD123", previousCode: "OLD123", isRefreshing: true, teamLoadFailed: false)
        #expect(shown == .loading)
    }

    @Test func newCodeShownOnlyOnceRead() {
        let shown = TeamCodeRotation.display(
            currentCode: "NEW456", previousCode: "OLD123", isRefreshing: false, teamLoadFailed: false)
        #expect(shown == .code("NEW456"))
    }

    @Test func successfulRefreshReturningSameCodeIsNotTrusted() {
        let shown = TeamCodeRotation.display(
            currentCode: "OLD123", previousCode: "OLD123", isRefreshing: false, teamLoadFailed: false)
        #expect(shown == .needsRetry)
    }

    @Test func noPendingRotationShowsCurrentCode() {
        let shown = TeamCodeRotation.display(
            currentCode: "ABC", previousCode: nil, isRefreshing: false, teamLoadFailed: true)
        #expect(shown == .code("ABC"))
    }
}

struct TeamSongCatalogStateTests {
    @Test func emptyAndLoadingIsLoading() {
        #expect(TeamSongCatalogState.derive(itemCount: 0, isLoading: true, failed: false) == .loading)
    }

    @Test func emptyAndFailedIsFailed() {
        #expect(TeamSongCatalogState.derive(itemCount: 0, isLoading: false, failed: true) == .failed)
    }

    @Test func emptyAndFinishedIsEmpty() {
        #expect(TeamSongCatalogState.derive(itemCount: 0, isLoading: false, failed: false) == .empty)
    }

    @Test func nonEmptyIsReadyEvenWhileRefreshing() {
        #expect(TeamSongCatalogState.derive(itemCount: 3, isLoading: true, failed: false) == .ready)
        #expect(TeamSongCatalogState.derive(itemCount: 3, isLoading: false, failed: true) == .ready)
    }
}
}

// MARK: - TR5 lazy rows and cached derived data

extension TeamRedesignTests {
private static func snapshotTeam(id: Int, current: Int = 0, last: Int = 0, promotable: Bool = false, active: Int = 0) -> TeamBasicInfo {
    TeamBasicInfo(
        id: id, displayName: "t\(id)", nameLastModifiedAt: 0, teamCode: "", leaderUserId: 0,
        style: "", remarks: "", promotable: promotable, lastMonthActivityPoints: last,
        currentActivityPoints: current, courseName: "", courseTrack1: "", courseTrack2: "",
        courseTrack3: "", courseHealth: 0, coursePrimaryErrorPenalty: 0,
        courseSecondaryErrorPenalty: 0, courseTertiaryErrorPenalty: 0, courseLastModifiedAt: 0,
        pinnedMessageId: nil, createdAt: 0, lastActivityAt: active)
}

struct TeamGroupedRowPositionTests {
    @Test func singleRowRoundsBothEnds() {
        let p = TeamGroupedRowPosition(index: 0, count: 1)
        #expect(p.roundsTop && p.roundsBottom)
    }

    @Test func firstMiddleLastRoundOnlyTheOuterEdges() {
        let first = TeamGroupedRowPosition(index: 0, count: 3)
        let middle = TeamGroupedRowPosition(index: 1, count: 3)
        let last = TeamGroupedRowPosition(index: 2, count: 3)
        #expect(first.roundsTop && !first.roundsBottom)
        #expect(!middle.roundsTop && !middle.roundsBottom)
        #expect(!last.roundsTop && last.roundsBottom)
    }

    @Test func onlyRowsAfterTheFirstDrawADivider() {
        #expect(!TeamGroupedRowPosition(index: 0, count: 3).hasDivider)
        #expect(TeamGroupedRowPosition(index: 1, count: 3).hasDivider)
    }
}

struct TeamNavTitleQuantizeTests {
    @Test func opacityMovesInTenthSteps() {
        #expect(TeamHomeLogic.quantizedNavTitleOpacity(titleMaxY: 200, barBottom: 100) == 0)
        #expect(TeamHomeLogic.quantizedNavTitleOpacity(titleMaxY: 80, barBottom: 100) == 1)
        // 8 / 16 = 0.5
        #expect(TeamHomeLogic.quantizedNavTitleOpacity(titleMaxY: 92, barBottom: 100) == 0.5)
    }

    @Test func nearbyPositionsShareOneValue() {
        let a = TeamHomeLogic.quantizedNavTitleOpacity(titleMaxY: 92, barBottom: 100)
        let b = TeamHomeLogic.quantizedNavTitleOpacity(titleMaxY: 91.8, barBottom: 100)
        #expect(a == b)
    }
}

struct TeamListSnapshotTests {
    @Test func entriesMatchTheLeaderboardLogicForBothScopes() {
        let teams = [TeamRedesignTests.snapshotTeam(id: 1, current: 5, last: 9), TeamRedesignTests.snapshotTeam(id: 2, current: 8, last: 1), TeamRedesignTests.snapshotTeam(id: 3)]
        let snapshot = TeamListSnapshot(teams)
        for scope in TeamLeaderboardScope.allCases {
            let expected = TeamLeaderboardLogic.entries(teams, scope: scope).map(\.team.id)
            #expect(snapshot.entries(for: scope).map(\.team.id) == expected)
        }
    }

    @Test func recommendedKeepsPromotableNewestFirst() {
        let teams = [
            TeamRedesignTests.snapshotTeam(id: 1, promotable: true, active: 10),
            TeamRedesignTests.snapshotTeam(id: 2, promotable: false, active: 99),
            TeamRedesignTests.snapshotTeam(id: 3, promotable: true, active: 30)]
        #expect(TeamListSnapshot(teams).recommended.map(\.id) == [3, 1])
    }

    @Test func rankDisplayFromEntriesEqualsRankDisplayFromTeams() {
        let teams = [TeamRedesignTests.snapshotTeam(id: 1, current: 5), TeamRedesignTests.snapshotTeam(id: 2, current: 8), TeamRedesignTests.snapshotTeam(id: 3)]
        let snapshot = TeamListSnapshot(teams)
        for id in [1, 2, 3, 99] {
            #expect(TeamCardLogic.rankDisplay(of: id, entries: snapshot.thisMonth) == TeamCardLogic.rankDisplay(of: id, in: teams))
        }
    }

    @MainActor
    @Test func teamModelRebuildsTheSnapshotWhenTheListChanges() {
        let model = CFQTeam()
        #expect(model.listSnapshot.thisMonth.isEmpty)
        model.list = [TeamRedesignTests.snapshotTeam(id: 1, current: 2, promotable: true), TeamRedesignTests.snapshotTeam(id: 2, current: 7)]
        #expect(model.listSnapshot.thisMonth.map(\.team.id) == [2, 1])
        #expect(model.listSnapshot.recommended.map(\.id) == [1])
    }
}
}

// MARK: - TR5 fix round 1: cached course ranking and activity groups

extension TeamRedesignTests {
struct TeamCurrentSnapshotTests {
    private static func info() -> TeamInfo {
        TeamInfo(
            info: TeamBasicInfo.empty, members: [member(1), member(2), member(3)], pendingMembers: [],
            activities: [activity(1, ts(2026, 12, 7, 10), userId: 1, "加入了团队"), activity(2, ts(2026, 12, 8, 9), userId: 2, "更新了组曲")],
            bulletinBoard: [],
            courseRecords: [record(3, scores: ["1000", "900", "800"]), record(1, scores: ["1000", "950", "900"]), record(2, scores: ["500", "500", "500"])])
    }

    @Test func rankingEqualsTheCourseLogicRanking() {
        let info = Self.info()
        let snapshot = TeamCurrentSnapshot(info, now: date(2026, 12, 8, 12), timeZone: shanghai)
        #expect(snapshot.courseRanking.map(\.userId) == TeamCourseLogic.ranking(info.courseRecords).map(\.userId))
    }

    @Test func standingFromRankingEqualsStandingFromRecords() {
        let info = Self.info()
        let snapshot = TeamCurrentSnapshot(info, now: date(2026, 12, 8, 12), timeZone: shanghai)
        for userId in [1, 2, 3, 99] {
            #expect(TeamCourseLogic.standing(of: userId, ranking: snapshot.courseRanking)
                == TeamCourseLogic.standing(of: userId, in: info.courseRecords))
        }
    }

    @Test func activityGroupsEqualTheActivityLogicGroups() {
        let info = Self.info()
        let now = date(2026, 12, 8, 12)
        let snapshot = TeamCurrentSnapshot(info, now: now, timeZone: shanghai)
        let expected = TeamActivityLogic.groups(info.activities, members: info.members, now: now, timeZone: shanghai)
        #expect(snapshot.activityGroups.map(\.title) == expected.map(\.title))
        #expect(snapshot.activityGroups.map { $0.rows.map(\.activity.id) } == expected.map { $0.rows.map(\.activity.id) })
    }

    @MainActor
    @Test func teamModelRebuildsTheSnapshotWhenCurrentChanges() {
        let model = CFQTeam()
        #expect(model.currentSnapshot.courseRanking.isEmpty)
        model.current = Self.info()
        #expect(model.currentSnapshot.courseRanking.map(\.userId) == [1, 3, 2])
        #expect(!model.currentSnapshot.activityGroups.isEmpty)
        model.current = TeamInfo.empty
        #expect(model.currentSnapshot.courseRanking.isEmpty)
    }
}

struct TeamLayoutLogicTests {
    @Test func difficultyChipsFlowAdaptivelyUpToTheLargestStandardSize() {
        for size in DynamicTypeSize.allCases where !size.isAccessibilitySize {
            #expect(TeamLayoutLogic.difficultyColumnCount(for: size) == nil)
        }
    }

    @Test func difficultyChipsUseOneColumnAtAccessibilitySizes() {
        for size in DynamicTypeSize.allCases where size.isAccessibilitySize {
            #expect(TeamLayoutLogic.difficultyColumnCount(for: size) == 1)
        }
    }

    @Test func kpiCardStacksOnlyAtAccessibilitySizes() {
        #expect(!TeamLayoutLogic.stacksKPIs(for: .large))
        #expect(!TeamLayoutLogic.stacksKPIs(for: .xxxLarge))
        #expect(TeamLayoutLogic.stacksKPIs(for: .accessibility1))
        #expect(TeamLayoutLogic.stacksKPIs(for: .accessibility5))
    }

    @Test func memberRowStacksOnlyAtAccessibilitySizes() {
        #expect(!TeamLayoutLogic.stacksRowValue(for: .xxxLarge))
        #expect(TeamLayoutLogic.stacksRowValue(for: .accessibility3))
    }

    @Test func contentColumnIsCappedAt680() {
        #expect(TeamLayoutLogic.columnMaxWidth == 680)
    }
}

}
