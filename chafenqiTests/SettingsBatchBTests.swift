//
//  SettingsBatchBTests.swift
//  chafenqiTests
//

import XCTest
@testable import chafenqi

final class SettingsBatchBTests: XCTestCase {
    // MARK: - Home arrangement

    func testDefaultArrangementMatchesHomeViewDefault() {
        XCTAssertEqual(HomeArrangementLogic.defaultArrangement, "最近动态|Rating分析|出勤记录|排行榜")
        XCTAssertEqual(HomeArrangementLogic.defaultModules.count, 4)
    }

    func testIsDefaultDetectsReorderAndMissingModules() {
        XCTAssertTrue(HomeArrangementLogic.isDefault("最近动态|Rating分析|出勤记录|排行榜"))
        XCTAssertFalse(HomeArrangementLogic.isDefault("Rating分析|最近动态|出勤记录|排行榜"))
        XCTAssertFalse(HomeArrangementLogic.isDefault("最近动态|Rating分析|出勤记录"))
        XCTAssertFalse(HomeArrangementLogic.isDefault(""))
    }

    func testArrangementStringRoundTripsThroughRows() {
        let rows = HomeModuleRow.rows(from: "排行榜|最近动态|Rating分析|出勤记录")
        XCTAssertEqual(HomeArrangementLogic.arrangement(from: rows), "排行榜|最近动态|Rating分析|出勤记录")
    }

    func testEveryDefaultModuleHasSummaryAndSymbol() {
        for name in HomeArrangementLogic.defaultModules {
            XCTAssertFalse(HomeArrangementLogic.summary(for: name).isEmpty, name)
            XCTAssertFalse(HomeArrangementLogic.symbol(for: name).isEmpty, name)
        }
    }

    // MARK: - BPM

    func testBPMNeedsFullWindow() {
        let short = Array(repeating: 0.1, count: ClickGameLogic.window - 1)
        XCTAssertEqual(ClickGameLogic.bpm(intervals: short), 0)
    }

    func testBPMOfSixteenthNotes() {
        // 16th notes at 150 BPM are 0.1s apart: 15 / 0.1 = 150.
        let steady = Array(repeating: 0.1, count: ClickGameLogic.window)
        XCTAssertEqual(ClickGameLogic.bpm(intervals: steady), 150, accuracy: 0.0001)
    }

    func testBPMOnlyUsesLatestWindow() {
        let intervals = Array(repeating: 1.0, count: 10) + Array(repeating: 0.1, count: ClickGameLogic.window)
        XCTAssertEqual(ClickGameLogic.bpm(intervals: intervals), 150, accuracy: 0.0001)
    }

    func testBPMIgnoresNonPositiveAverage() {
        XCTAssertEqual(ClickGameLogic.bpm(intervals: Array(repeating: 0, count: ClickGameLogic.window)), 0)
    }

    func testTrackerCountsAndTracksMaximum() {
        var tracker = ClickTapTracker()
        var t = 100.0
        for _ in 0...ClickGameLogic.window { // window + 1 taps -> window intervals
            tracker.registerTap(at: t)
            t += 0.1
        }
        XCTAssertEqual(tracker.count, ClickGameLogic.window + 1)
        XCTAssertEqual(tracker.currentBPM, 150, accuracy: 0.001)
        XCTAssertEqual(tracker.maxBPM, 150, accuracy: 0.001)
        // A slower tap lowers the current speed but keeps the maximum.
        tracker.registerTap(at: t + 0.5)
        XCTAssertLessThan(tracker.currentBPM, 150)
        XCTAssertEqual(tracker.maxBPM, 150, accuracy: 0.001)
    }

    func testTrackerStartsNewRunAfterPause() {
        var tracker = ClickTapTracker()
        tracker.registerTap(at: 10)
        tracker.registerTap(at: 10.2)
        tracker.registerTap(at: 10.2 + ClickTapTracker.resetGap + 1)
        XCTAssertEqual(tracker.count, 1)
        XCTAssertEqual(tracker.currentBPM, 0)
    }

    func testTrackerResetClearsEverything() {
        var tracker = ClickTapTracker()
        for i in 0..<20 { tracker.registerTap(at: Double(i) * 0.1) }
        tracker.reset()
        XCTAssertEqual(tracker.count, 0)
        XCTAssertEqual(tracker.maxBPM, 0)
        XCTAssertEqual(tracker.currentBPM, 0)
    }

    // MARK: - Log filter

    func testLogFilterLevels() {
        XCTAssertTrue(LogFilter.all.matches(.debug))
        XCTAssertTrue(LogFilter.all.matches(.critical))
        XCTAssertTrue(LogFilter.info.matches(.info))
        XCTAssertFalse(LogFilter.info.matches(.debug))
        XCTAssertTrue(LogFilter.warn.matches(.warning))
        XCTAssertFalse(LogFilter.warn.matches(.error))
        XCTAssertTrue(LogFilter.error.matches(.error))
        XCTAssertTrue(LogFilter.error.matches(.critical))
        XCTAssertFalse(LogFilter.error.matches(.warning))
        XCTAssertFalse(LogFilter.warn.matches(.debug))
        XCTAssertFalse(LogFilter.error.matches(.debug))
    }

    func testLogRowsAreNewestFirstWithUniqueIDs() {
        let utc = TimeZone(secondsFromGMT: 0)!
        let logs = [
            Logger.Log(timestamp: 1_767_600_540, level: .info, message: "a"),
            Logger.Log(timestamp: 1_767_600_540, level: .error, message: "b"),
        ]
        let rows = LogRow.rows(from: logs, timeZone: utc)
        XCTAssertEqual(rows.map(\.message), ["b", "a"])
        XCTAssertEqual(Set(rows.map(\.id)).count, 2)
        XCTAssertEqual(rows[0].time, "2026-01-05 08:09:00")
        XCTAssertEqual(rows[0].copyText, "2026-01-05 08:09:00 ERROR b")
    }

    func testLogTimestampFormat() {
        XCTAssertEqual(SettingsLogic.logTimestamp(1_767_600_540, timeZone: TimeZone(secondsFromGMT: 0)!), "2026-01-05 08:09:00")
        XCTAssertEqual(SettingsLogic.logTimestamp(1_767_600_540, timeZone: TimeZone(secondsFromGMT: 9 * 3600)!), "2026-01-05 17:09:00")
    }

    // MARK: - Sponsors

    func testSponsorPrepareReversesThenDeduplicates() {
        XCTAssertEqual(SponsorLogic.prepare(["a", "b", "a", "c"]), ["c", "a", "b"])
        XCTAssertEqual(SponsorLogic.prepare([]), [])
    }

    func testSponsorVisibleCollapsesBeyondLimit() {
        let list = (0..<15).map(String.init)
        XCTAssertEqual(SponsorLogic.visible(list, expanded: false).count, SponsorLogic.collapsedLimit)
        XCTAssertEqual(SponsorLogic.visible(list, expanded: true).count, 15)
        XCTAssertFalse(SponsorLogic.canCollapse(Array(list.prefix(10))))
        XCTAssertTrue(SponsorLogic.canCollapse(list))
    }
}
