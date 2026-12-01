//
//  DaysSinceLastPlayedTests.swift
//  chafenqiTests
//

import XCTest
@testable import chafenqi

final class DaysSinceLastPlayedTests: XCTestCase {
    private let day = 86400
    private let now = 1_000_000_000

    func testOnlyMaimaiPlayed() {
        XCTAssertEqual(HomeView.daysSinceLastPlayed(maiLatest: now - 5 * day, chuLatest: nil, now: now), 5)
    }

    func testOnlyChunithmPlayed() {
        XCTAssertEqual(HomeView.daysSinceLastPlayed(maiLatest: nil, chuLatest: now - 3 * day, now: now), 3)
    }

    func testBothPlayedTakesSmallerGap() {
        XCTAssertEqual(
            HomeView.daysSinceLastPlayed(maiLatest: now - 10 * day, chuLatest: now - 2 * day, now: now), 2)
    }

    func testNeitherPlayed() {
        XCTAssertNil(HomeView.daysSinceLastPlayed(maiLatest: nil, chuLatest: nil, now: now))
    }
}
