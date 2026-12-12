//
//  UpdaterAuxTests.swift
//  chafenqiTests
//
//  Batch 8: cookie status loading, fish sync outcomes, fish token mapping, QR cache.
//

import XCTest
@testable import chafenqi

final class UpdaterAuxTests: XCTestCase {
    private struct Boom: Error {}

    // MARK: - UP12 cookie status

    func testCookieStatusFromResult() {
        XCTAssertEqual(UpdaterCookieStatus(result: .success(true)), .hasData)
        XCTAssertEqual(UpdaterCookieStatus(result: .success(false)), .noData)
        XCTAssertEqual(UpdaterCookieStatus(result: .failure(Boom())), .failed)
    }

    func testCookieStatusesLoadBothSucceed() async {
        let result = await UpdaterCookieStatuses.load(mai: { true }, chu: { false })
        XCTAssertEqual(result, UpdaterCookieStatuses(mai: .hasData, chu: .noData))
    }

    func testCookieStatusesOneSideFailureDoesNotAffectOther() async {
        let a = await UpdaterCookieStatuses.load(mai: { throw Boom() }, chu: { true })
        XCTAssertEqual(a, UpdaterCookieStatuses(mai: .failed, chu: .hasData))
        let b = await UpdaterCookieStatuses.load(mai: { false }, chu: { throw Boom() })
        XCTAssertEqual(b, UpdaterCookieStatuses(mai: .noData, chu: .failed))
    }

    func testCookieStatusesInitialIsLoading() {
        XCTAssertEqual(UpdaterCookieStatuses.initial, UpdaterCookieStatuses(mai: .loading, chu: .loading))
    }

    // MARK: - UP15 fish sync outcome

    func testFishSyncConfirmed() {
        XCTAssertEqual(UpdaterFishSyncOutcome.resolve(requested: true, writeResult: .success(true), confirmedValue: "true"), .confirmed)
        XCTAssertEqual(UpdaterFishSyncOutcome.resolve(requested: false, writeResult: .success(true), confirmedValue: "false"), .confirmed)
    }

    func testFishSyncWriteFailed() {
        XCTAssertEqual(UpdaterFishSyncOutcome.resolve(requested: true, writeResult: .success(false), confirmedValue: "false"), .writeFailed)
        XCTAssertEqual(UpdaterFishSyncOutcome.resolve(requested: true, writeResult: .failure(Boom()), confirmedValue: ""), .writeFailed)
        // Server explicitly reports the old value: the write did not take effect.
        XCTAssertEqual(UpdaterFishSyncOutcome.resolve(requested: true, writeResult: .success(true), confirmedValue: "false"), .writeFailed)
    }

    func testFishSyncWrittenButUnconfirmed() {
        XCTAssertEqual(UpdaterFishSyncOutcome.resolve(requested: true, writeResult: .success(true), confirmedValue: ""), .unconfirmed)
        XCTAssertEqual(UpdaterFishSyncOutcome.resolve(requested: false, writeResult: .success(true), confirmedValue: "garbage"), .unconfirmed)
    }

    func testFishSyncRowMessages() {
        XCTAssertEqual(UpdaterFishSyncOutcome.writeFailed.rowMessage, "同步失败，请重试")
        XCTAssertEqual(UpdaterFishSyncOutcome.unconfirmed.rowMessage, "设置已提交，暂未确认")
        XCTAssertNil(UpdaterFishSyncOutcome.confirmed.rowMessage)
    }

    // MARK: - UP15 fish token mapping

    func testFishTokenStatusMapping() {
        XCTAssertEqual(FishTokenStatus(statusCode: 200), .valid)
        XCTAssertEqual(FishTokenStatus(statusCode: 401), .expired)
        XCTAssertEqual(FishTokenStatus(statusCode: 403), .expired)
        XCTAssertEqual(FishTokenStatus(statusCode: 500), .unknown)
        XCTAssertEqual(FishTokenStatus(statusCode: 502), .unknown)
        XCTAssertEqual(FishTokenStatus(statusCode: nil), .unknown)
    }

    // MARK: - UP11 QR cache

    func testQRCodeSameStringReturnsCachedObject() throws {
        let s = "https://example.com/upload?token=cache-test-\(UUID().uuidString)"
        let a = try XCTUnwrap(s.makeQRCode(correctionLevel: "H"))
        let b = try XCTUnwrap(s.makeQRCode(correctionLevel: "H"))
        XCTAssertTrue(a === b)
    }

    func testQRCodeCacheKeyedByCorrectionLevel() throws {
        let s = "level-test-\(UUID().uuidString)"
        let h = try XCTUnwrap(s.makeQRCode(correctionLevel: "H"))
        let m = try XCTUnwrap(s.makeQRCode(correctionLevel: "M"))
        XCTAssertFalse(h === m)
    }

    func testQRCodeEmptyStringReturnsNil() {
        XCTAssertNil("".makeQRCode(correctionLevel: "H"))
    }
}
