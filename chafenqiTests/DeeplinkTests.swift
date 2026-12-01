import XCTest
@testable import chafenqi

final class DeeplinkTests: XCTestCase {
    private func url(_ s: String) -> URL { URL(string: s)! }

    func testTabIdentifierParsesAllHosts() {
        XCTAssertEqual(url("chafenqi://home").tabIdentifier, .home)
        XCTAssertEqual(url("chafenqi://recent").tabIdentifier, .recent)
        XCTAssertEqual(url("chafenqi://list").tabIdentifier, .list)
        XCTAssertEqual(url("chafenqi://tool").tabIdentifier, .tool)
        XCTAssertEqual(url("chafenqi://upload").tabIdentifier, .upload)
    }

    func testRefreshIsActionNotTab() {
        let u = url("chafenqi://refresh")
        XCTAssertEqual(u.action, .refresh)
        XCTAssertNil(u.tabIdentifier)
    }

    func testNonChafenqiSchemeReturnsNil() {
        let u = url("https://home")
        XCTAssertNil(u.tabIdentifier)
        XCTAssertNil(u.action)
        XCTAssertNil(url("other://refresh").action)
    }

    func testUnknownHostReturnsNil() {
        XCTAssertNil(url("chafenqi://nothing").tabIdentifier)
        XCTAssertNil(url("chafenqi://nothing").action)
    }

    func testRootTabMapping() {
        XCTAssertEqual(TabIdentifier.home.rootTab, .home)
        XCTAssertEqual(TabIdentifier.recent.rootTab, .home)
        XCTAssertEqual(TabIdentifier.upload.rootTab, .updater)
        XCTAssertEqual(TabIdentifier.tool.rootTab, .updater)
        XCTAssertEqual(TabIdentifier.list.rootTab, .songs)
    }
}
