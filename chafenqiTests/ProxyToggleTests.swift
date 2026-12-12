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

    private func jump(previous: NEVPNStatus?, current: NEVPNStatus, autoJump: Bool = true,
                      awaiting: Bool = true, visible: Bool = true, active: Bool = true) -> Bool {
        UpdaterView.shouldAutoJump(previous: previous, current: current, autoJump: autoJump,
                                   awaitingUserConnect: awaiting, isScreenVisible: visible, isSceneActive: active)
    }

    func testAutoJumpOnlyOnTransitionToConnected() {
        XCTAssertTrue(jump(previous: nil, current: .connected))
        XCTAssertTrue(jump(previous: .connecting, current: .connected))
        XCTAssertTrue(jump(previous: .disconnected, current: .connected))
    }

    func testAutoJumpNotRepeated() {
        XCTAssertFalse(jump(previous: .connected, current: .connected))
    }

    func testAutoJumpDisabledOrNotConnected() {
        XCTAssertFalse(jump(previous: .connecting, current: .connected, autoJump: false))
        XCTAssertFalse(jump(previous: .connected, current: .disconnecting))
        XCTAssertFalse(jump(previous: nil, current: .connecting))
    }

    func testAutoJumpRequiresUserInitiatedConnect() {
        XCTAssertFalse(jump(previous: nil, current: .connected, awaiting: false))
        XCTAssertFalse(jump(previous: .connecting, current: .connected, awaiting: false))
    }

    func testAutoJumpIgnoresReassertingToConnected() {
        XCTAssertFalse(jump(previous: .reasserting, current: .connected))
    }

    func testAutoJumpRequiresVisibleActiveScreen() {
        XCTAssertFalse(jump(previous: .connecting, current: .connected, visible: false))
        XCTAssertFalse(jump(previous: .connecting, current: .connected, active: false))
    }
}

final class UpdaterEntryFixTests: XCTestCase {
    // UP16
    func testQRCodeInitialModeFollowsGame() {
        XCTAssertEqual(UpdaterQRCodeView.initialMode(for: .chunithm), 0)
        XCTAssertEqual(UpdaterQRCodeView.initialMode(for: .maimai), 1)
        XCTAssertEqual(UpdaterQRCodeView(maiStr: "a", chuStr: "b", initialGame: .chunithm).initialSelectedMode, 0)
    }

    // UP4
    func testProxyPhaseLoadStates() {
        XCTAssertEqual(UpdaterProxyPhase.resolve(loadState: .loading, hasManager: false, status: nil, isSubmitting: false, lastError: nil), .loading)
        XCTAssertEqual(UpdaterProxyPhase.resolve(loadState: .failed(message: "x"), hasManager: false, status: nil, isSubmitting: false, lastError: nil), .loadFailed("x"))
        XCTAssertEqual(UpdaterProxyPhase.resolve(loadState: .loaded, hasManager: false, status: nil, isSubmitting: false, lastError: nil), .notInstalled)
    }

    func testProxyPhaseInstalled() {
        XCTAssertEqual(UpdaterProxyPhase.resolve(loadState: .loaded, hasManager: true, status: .connected, isSubmitting: false, lastError: nil), .idle(.connected))
        XCTAssertEqual(UpdaterProxyPhase.resolve(loadState: .loaded, hasManager: true, status: .disconnected, isSubmitting: true, lastError: "e"), .submitting)
        XCTAssertEqual(UpdaterProxyPhase.resolve(loadState: .loaded, hasManager: true, status: .disconnected, isSubmitting: false, lastError: "e"), .failed("e"))
    }

    func testSubmissionSettles() {
        XCTAssertTrue(UpdaterProxyPhase.isSubmissionSettled(starting: true, status: .connected))
        XCTAssertFalse(UpdaterProxyPhase.isSubmissionSettled(starting: true, status: .connecting))
        XCTAssertTrue(UpdaterProxyPhase.isSubmissionSettled(starting: false, status: .disconnected))
        XCTAssertFalse(UpdaterProxyPhase.isSubmissionSettled(starting: false, status: .disconnecting))
    }

    func testTunnelErrorMessages() {
        let denied = NSError(domain: NEVPNErrorDomain, code: NEVPNError.configurationReadWriteFailed.rawValue)
        XCTAssertEqual(TunnelErrorText.message(for: denied), "需要在系统弹窗中允许添加 VPN 配置")
        let other = NSError(domain: "x", code: 1, userInfo: [NSLocalizedDescriptionKey: "boom"])
        XCTAssertEqual(TunnelErrorText.message(for: other), "boom")
    }
}
