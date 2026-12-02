//
//  LogoutTests.swift
//  chafenqiTests
//

import XCTest
@testable import chafenqi

@MainActor
final class LogoutTests: XCTestCase {
    func testLogoutClearsSharedCredentials() {
        let suite = "test-\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            return XCTFail("cannot create suite")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("token", forKey: "JWT")
        defaults.set("alice", forKey: "currentUser")

        let user = CFQNUser()
        user.logout(sharedDefaults: defaults)

        XCTAssertNil(defaults.object(forKey: "JWT"))
        XCTAssertNil(defaults.object(forKey: "currentUser"))
    }

    func testLogoutKeepsDidLoginFalseWhenAlreadyLoggedOut() {
        let suite = "test-\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            return XCTFail("cannot create suite")
        }
        defer { defaults.removePersistentDomain(forName: suite) }

        let user = CFQNUser()
        XCTAssertFalse(user.didLogin)
        user.logout(sharedDefaults: defaults)
        XCTAssertFalse(user.didLogin)
    }

    func testLogoutSetsDidLoginFalseWhenLoggedIn() {
        let suite = "test-\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            return XCTFail("cannot create suite")
        }
        defer { defaults.removePersistentDomain(forName: suite) }

        let user = CFQNUser()
        user.didLogin = true
        user.logout(sharedDefaults: defaults)
        XCTAssertFalse(user.didLogin)
    }
}
