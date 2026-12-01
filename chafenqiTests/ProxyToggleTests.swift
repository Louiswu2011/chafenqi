import XCTest
import NetworkExtension
@testable import chafenqi

final class ProxyToggleTests: XCTestCase {
    func testDisplayedOn() {
        XCTAssertTrue(UpdaterView.isProxyDisplayedOn(.connected))
        XCTAssertTrue(UpdaterView.isProxyDisplayedOn(.connecting))
        XCTAssertTrue(UpdaterView.isProxyDisplayedOn(.reasserting))
    }

    func testDisplayedOff() {
        XCTAssertFalse(UpdaterView.isProxyDisplayedOn(.disconnected))
        XCTAssertFalse(UpdaterView.isProxyDisplayedOn(.disconnecting))
        XCTAssertFalse(UpdaterView.isProxyDisplayedOn(.invalid))
    }

    func testAutoJumpOnlyOnTransitionToConnected() {
        XCTAssertTrue(UpdaterView.shouldAutoJump(previous: nil, current: .connected, autoJump: true))
        XCTAssertTrue(UpdaterView.shouldAutoJump(previous: .connecting, current: .connected, autoJump: true))
        XCTAssertTrue(UpdaterView.shouldAutoJump(previous: .disconnected, current: .connected, autoJump: true))
    }

    func testAutoJumpNotRepeated() {
        XCTAssertFalse(UpdaterView.shouldAutoJump(previous: .connected, current: .connected, autoJump: true))
    }

    func testAutoJumpDisabledOrNotConnected() {
        XCTAssertFalse(UpdaterView.shouldAutoJump(previous: .connecting, current: .connected, autoJump: false))
        XCTAssertFalse(UpdaterView.shouldAutoJump(previous: .connected, current: .disconnecting, autoJump: true))
        XCTAssertFalse(UpdaterView.shouldAutoJump(previous: nil, current: .connecting, autoJump: true))
    }
}
