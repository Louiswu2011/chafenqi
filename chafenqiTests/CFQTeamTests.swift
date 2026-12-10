//
//  CFQTeamTests.swift
//  chafenqiTests
//

import XCTest
@testable import chafenqi

private func makeBasic(id: Int, points: Int = 0) -> TeamBasicInfo {
    TeamBasicInfo(
        id: id, displayName: "team\(id)", nameLastModifiedAt: 0, teamCode: "", leaderUserId: 0,
        style: "", remarks: "", promotable: false, lastMonthActivityPoints: 0,
        currentActivityPoints: points, courseName: "", courseTrack1: "", courseTrack2: "",
        courseTrack3: "", courseHealth: 0, coursePrimaryErrorPenalty: 0,
        courseSecondaryErrorPenalty: 0, courseTertiaryErrorPenalty: 0, courseLastModifiedAt: 0,
        pinnedMessageId: nil, createdAt: 0, lastActivityAt: 0)
}

/// Mode 0 answers slowly, other modes answer at once. Team id equals `mode + 1`.
private struct SlowThenFastFetcher: CFQTeamFetching {
    var slowMode = 0
    var slowNanos: UInt64 = 300_000_000

    func fetchCurrentTeam(token: String, mode: Int) async -> Int? {
        if mode == slowMode { try? await Task.sleep(nanoseconds: slowNanos) }
        return mode + 1
    }

    func fetchTeamInfo(token: String, mode: Int, teamId: Int) async -> TeamInfo? {
        TeamInfo(
            info: makeBasic(id: teamId), members: [], pendingMembers: [], activities: [],
            bulletinBoard: [], courseRecords: [])
    }

    func fetchAllTeams(token: String, mode: Int) async -> [TeamBasicInfo] {
        [makeBasic(id: mode + 1, points: 5), makeBasic(id: 100 + mode, points: 9)]
    }
}

@MainActor
final class CFQTeamTests: XCTestCase {
    /// M4: a slow mode-0 refresh started first must not overwrite the newer mode-1 result.
    func testLatestRefreshWins() async {
        let team = CFQTeam(fetcher: SlowThenFastFetcher())
        let slow = team.refresh(token: "t", mode: 0)
        let fast = team.refresh(token: "t", mode: 1)
        await fast.value
        await slow.value

        XCTAssertEqual(team.currentTeamId, 2)
        XCTAssertEqual(team.current.info.id, 2)
        XCTAssertEqual(team.list.map(\.id), [2, 101])
        XCTAssertEqual(team.listSnapshot.thisMonth.map(\.team.id), [101, 2])
        XCTAssertFalse(team.isLoading)
    }

    func testIsLoadingTrueWhileInFlightThenFalse() async {
        let team = CFQTeam(fetcher: SlowThenFastFetcher())
        let task = team.refresh(token: "t", mode: 0)
        XCTAssertTrue(team.isLoading)
        await task.value
        XCTAssertFalse(team.isLoading)
        XCTAssertEqual(team.current.info.id, 1)
    }

    /// A superseded refresh never touches published state, even when it finishes while the newer one is loading.
    func testCancelledRefreshWritesNothing() async {
        let team = CFQTeam(fetcher: SlowThenFastFetcher())
        let slow = team.refresh(token: "t", mode: 0)
        let fast = team.refresh(token: "t", mode: 1)
        await slow.value
        // The slow task finished first or not; the fast one is the only writer.
        await fast.value
        XCTAssertEqual(team.current.info.id, 2)
    }
}
