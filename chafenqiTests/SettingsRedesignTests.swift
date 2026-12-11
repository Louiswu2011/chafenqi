//
//  SettingsRedesignTests.swift
//  chafenqiTests
//

import XCTest
@testable import chafenqi

final class SettingsRedesignTests: XCTestCase {
    private let utc = TimeZone(secondsFromGMT: 0)!
    // 2026-01-05 08:09:00 UTC
    private let sample: TimeInterval = 1_767_600_540

    // MARK: - App update prompt

    func testShouldPromptAppUpdate() {
        XCTAssertFalse(SettingsLogic.shouldPromptAppUpdate(autoCheck: false, installed: 100, latest: 101, dismissed: false))
        XCTAssertTrue(SettingsLogic.shouldPromptAppUpdate(autoCheck: true, installed: 100, latest: 101, dismissed: false))
        XCTAssertFalse(SettingsLogic.shouldPromptAppUpdate(autoCheck: true, installed: 100, latest: 100, dismissed: false))
        XCTAssertFalse(SettingsLogic.shouldPromptAppUpdate(autoCheck: true, installed: 100, latest: 101, dismissed: true))
        XCTAssertFalse(SettingsLogic.shouldPromptAppUpdate(autoCheck: true, installed: 100, latest: nil, dismissed: false))
    }

    @MainActor
    func testAutoCheckAppUpdateDefaultsToOn() {
        UserDefaults.standard.removeObject(forKey: "settingsAutoCheckAppUpdate")
        XCTAssertTrue(CFQNUser().shouldAutoCheckAppUpdate)
    }

    // MARK: - Membership

    func testMembershipActiveShowsExpiry() {
        let text = SettingsLogic.membershipSubtitle(isPremium: true, premiumUntil: sample, timeZone: utc)
        XCTAssertEqual(text, "订阅有效至 2026年1月5日")
        XCTAssertEqual(SettingsLogic.membershipState(isPremium: true, premiumUntil: sample), .active)
    }

    func testMembershipExpiredShowsExpiredDate() {
        let text = SettingsLogic.membershipSubtitle(isPremium: false, premiumUntil: sample, timeZone: utc)
        XCTAssertEqual(text, "会员已于 2026年1月5日 过期")
        XCTAssertEqual(SettingsLogic.membershipState(isPremium: false, premiumUntil: sample), .expired)
    }

    func testMembershipNeverIsEmpty() {
        XCTAssertEqual(SettingsLogic.membershipSubtitle(isPremium: false, premiumUntil: 0, timeZone: utc), "")
        XCTAssertEqual(SettingsLogic.membershipState(isPremium: false, premiumUntil: 0), .never)
    }

    // MARK: - Masking

    func testMaskQQ() {
        XCTAssertEqual(SettingsLogic.maskQQ("104123402"), "104••••02")
        XCTAssertEqual(SettingsLogic.maskQQ("10412340299"), "104••••••99")
        XCTAssertEqual(SettingsLogic.maskQQ("123456"), "12•••6")
        XCTAssertEqual(SettingsLogic.maskQQ("1234"), "1234")
        XCTAssertEqual(SettingsLogic.maskQQ(""), "")
    }

    func testMaskToken() {
        XCTAssertEqual(SettingsLogic.maskToken("eyJhbGciOi9xQ2"), "eyJh••••9xQ2")
        XCTAssertEqual(SettingsLogic.maskToken("abcd1234"), "••••")
        XCTAssertEqual(SettingsLogic.maskToken(""), "")
    }

    // MARK: - Redeem code / QQ validation

    func testNormalizeRedeemCode() {
        XCTAssertEqual(SettingsLogic.normalizeRedeemCode(" ab cd-12\n"), "ABCD-12")
        XCTAssertEqual(SettingsLogic.normalizeRedeemCode("  "), "")
    }

    func testValidateQQ() {
        XCTAssertEqual(SettingsLogic.validateQQ(""), .empty)
        XCTAssertEqual(SettingsLogic.validateQQ("12a45"), .notNumeric)
        XCTAssertEqual(SettingsLogic.validateQQ("12345"), .valid)
        XCTAssertNil(SettingsLogic.QQValidation.valid.message)
        XCTAssertEqual(SettingsLogic.QQValidation.empty.message, "QQ号不能为空")
        XCTAssertEqual(SettingsLogic.QQValidation.notNumeric.message, "QQ号只能包含数字")
    }

    // MARK: - Song list update time (T1)

    func testSongListSubtitle() {
        let date = Date(timeIntervalSince1970: sample)
        XCTAssertEqual(SettingsLogic.songListSubtitle(updatedAt: date, timeZone: utc), "上次更新：2026-01-05 08:09")
        XCTAssertEqual(SettingsLogic.songListSubtitle(updatedAt: nil, timeZone: utc), "尚未缓存")
    }

    private func makeDefaults() -> UserDefaults {
        let suite = "SettingsRedesignTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }
        return defaults
    }

    func testSongListUpdatedAtPrefersDefaults() throws {
        let defaults = makeDefaults()
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).json")
        try Data("{}".utf8).write(to: file)
        addTeardownBlock { try? FileManager.default.removeItem(at: file) }
        let recorded = Date(timeIntervalSince1970: 1_700_000_000)
        CFQPersistentData.recordSongListUpdate(defaults: defaults, now: recorded)
        XCTAssertEqual(CFQPersistentData.songListUpdatedAt(defaults: defaults, file: file), recorded)
    }

    func testSongListUpdatedAtFallsBackToFileDate() throws {
        let defaults = makeDefaults()
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).json")
        try Data("{}".utf8).write(to: file)
        addTeardownBlock { try? FileManager.default.removeItem(at: file) }
        let modified = Date(timeIntervalSince1970: 1_650_000_000)
        try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: file.path)
        XCTAssertEqual(CFQPersistentData.songListUpdatedAt(defaults: defaults, file: file), modified)
    }

    func testSongListUpdatedAtNilWhenNothingCached() {
        let defaults = makeDefaults()
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).json")
        XCTAssertNil(CFQPersistentData.songListUpdatedAt(defaults: defaults, file: file))
    }
}
