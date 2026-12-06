//
//  ChartPreviewIdleTimerTests.swift
//  chafenqiTests
//

import XCTest
@testable import chafenqi

final class ChartPreviewIdleTimerTests: XCTestCase {
    private func make(initial: Bool) -> (ChartPreviewIdleTimerGuard, () -> Bool) {
        var value = initial
        let g = ChartPreviewIdleTimerGuard(get: { value }, set: { value = $0 })
        return (g, { value })
    }

    func testEnterDisablesIdleTimerAndExitRestoresFalse() {
        let (g, value) = make(initial: false)
        g.enter()
        XCTAssertTrue(value())
        g.exit()
        XCTAssertFalse(value())
    }

    func testExitRestoresPreviousTrue() {
        let (g, value) = make(initial: true)
        g.enter()
        g.exit()
        XCTAssertTrue(value())
    }

    func testRepeatedEnterKeepsOriginalValue() {
        let (g, value) = make(initial: false)
        g.enter()
        g.enter()
        g.exit()
        XCTAssertFalse(value())
    }

    func testExitWithoutEnterDoesNothing() {
        let (g, value) = make(initial: true)
        g.exit()
        XCTAssertTrue(value())
    }
}
