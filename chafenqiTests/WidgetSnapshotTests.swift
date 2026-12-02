//
//  WidgetSnapshotTests.swift
//  chafenqiTests
//

import XCTest
@testable import chafenqi

final class WidgetSnapshotTests: XCTestCase {
    private func makeDefaults() -> UserDefaults {
        let suite = "test-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }
        return defaults
    }

    private func maiInfo(_ nickname: String) -> UserMaimaiPlayerInfoEntry {
        UserMaimaiPlayerInfoEntry(
            timestamp: 1, nickname: nickname, trophy: "", rating: 1, maxRating: 1, stars: 0,
            charUrl: "", gradeUrl: "", playCount: 1, stats: "")
    }

    private func chuInfo(_ nickname: String) -> UserChunithmPlayerInfo {
        UserChunithmPlayerInfo(
            timestamp: 1, nickname: nickname, level: "1", trophy: "", plate: "", dan: 0, ribbon: 0,
            rating: 1, maxRating: 1, rawOverpower: 0, percentOverpower: 0, lastPlayedDate: 0,
            friendCode: "", currentGold: 0, totalGold: 0, playCount: 1, charName: "", charUrl: "",
            charRank: "", charExp: 0, charIllust: "", ghostStatue: 0, silverStatue: 0,
            goldStatue: 0, rainbowStatue: 0)
    }

    private func controller() -> WidgetDataController {
        WidgetDataController(storeURL: URL(fileURLWithPath: "/dev/null"))
    }

    private func dataA() -> WidgetData {
        var data = WidgetData(username: "A", isPremium: true)
        data.maimaiInfo = maiInfo("mai-A")
        data.chunithmInfo = chuInfo("chu-A")
        data.maiCover = Data([1])
        data.chuCover = Data([2])
        data.maiBg = Data([3])
        data.chuBg = Data([4])
        data.maiChar = Data([5])
        data.chuChar = Data([6])
        var custom = WidgetData.Customization()
        custom.maiBgBlur = 7
        data.custom = custom
        return data
    }

    func testSnapshotContainsCurrentUsersBothGames() throws {
        let c = controller()
        let d = makeDefaults()
        try c.save(data: dataA())
        d.set("A", forKey: "currentUser")

        let snap = UserInfoFetcher.loadSnapshot(defaults: d, controller: c)
        XCTAssertTrue(snap.isPremium)
        XCTAssertEqual(snap.maimai?.nickname, "mai-A")
        XCTAssertEqual(snap.chunithm?.nickname, "chu-A")
        XCTAssertEqual(snap.maiCover, Data([1]))
        XCTAssertEqual(snap.chuChar, Data([6]))
        XCTAssertEqual(snap.custom?.maiBgBlur, 7)
    }

    func testSnapshotIsEmptyAfterLogoutEvenIfReadBefore() throws {
        let c = controller()
        let d = makeDefaults()
        try c.save(data: dataA())
        d.set("A", forKey: "currentUser")
        XCTAssertNotNil(UserInfoFetcher.loadSnapshot(defaults: d, controller: c).maimai)

        d.removeObject(forKey: "currentUser")
        let snap = UserInfoFetcher.loadSnapshot(defaults: d, controller: c)
        XCTAssertFalse(snap.isPremium)
        XCTAssertNil(snap.maimai)
        XCTAssertNil(snap.chunithm)
        XCTAssertTrue(snap.maiCover.isEmpty)
        XCTAssertNil(snap.custom)
    }

    func testSwitchingToMaimaiOnlyNonPremiumUserDropsPreviousUsersData() throws {
        let c = controller()
        let d = makeDefaults()
        try c.save(data: dataA())
        d.set("A", forKey: "currentUser")
        _ = UserInfoFetcher.loadSnapshot(defaults: d, controller: c)

        var b = WidgetData(username: "B", isPremium: false)
        b.maimaiInfo = maiInfo("mai-B")
        b.maiCover = Data([9])
        try c.save(data: b)
        d.set("B", forKey: "currentUser")

        let snap = UserInfoFetcher.loadSnapshot(defaults: d, controller: c)
        XCTAssertFalse(snap.isPremium)
        XCTAssertEqual(snap.maimai?.nickname, "mai-B")
        XCTAssertNil(snap.chunithm)
        XCTAssertNil(snap.chuRecentOne)
        XCTAssertTrue(snap.chuCover.isEmpty)
        XCTAssertTrue(snap.chuChar.isEmpty)
        XCTAssertEqual(snap.maiCover, Data([9]))
        XCTAssertNil(snap.custom)
    }

    func testUserWithoutRowGivesEmptySnapshot() throws {
        let c = controller()
        let d = makeDefaults()
        try c.save(data: dataA())
        d.set("C", forKey: "currentUser")

        let snap = UserInfoFetcher.loadSnapshot(defaults: d, controller: c)
        XCTAssertNil(snap.maimai)
        XCTAssertNil(snap.chunithm)
        XCTAssertTrue(snap.maiCover.isEmpty)
        XCTAssertFalse(snap.isPremium)
    }

    func testConcurrentReadsDoNotMixUsers() async throws {
        let c = controller()
        let dA = makeDefaults()
        let dB = makeDefaults()
        try c.save(data: dataA())
        var b = WidgetData(username: "B", isPremium: false)
        b.maimaiInfo = maiInfo("mai-B")
        try c.save(data: b)
        dA.set("A", forKey: "currentUser")
        dB.set("B", forKey: "currentUser")

        for _ in 0..<20 {
            async let a = Task { UserInfoFetcher.loadSnapshot(defaults: dA, controller: c) }.value
            async let bb = Task { UserInfoFetcher.loadSnapshot(defaults: dB, controller: c) }.value
            let (sa, sb) = await (a, bb)
            XCTAssertEqual(sa.maimai?.nickname, "mai-A")
            XCTAssertEqual(sa.chunithm?.nickname, "chu-A")
            XCTAssertEqual(sb.maimai?.nickname, "mai-B")
            XCTAssertNil(sb.chunithm)
        }
    }
}
