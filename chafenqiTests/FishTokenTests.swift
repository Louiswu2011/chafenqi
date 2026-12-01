//
//  FishTokenTests.swift
//  chafenqiTests
//

import XCTest
@testable import chafenqi

final class FishTokenTests: XCTestCase {
    func testNilCookie() {
        XCTAssertNil(TokenUploderView.parseFishToken(setCookie: nil))
    }

    func testNoEqualSign() {
        XCTAssertNil(TokenUploderView.parseFishToken(setCookie: "jwt_token"))
        XCTAssertNil(TokenUploderView.parseFishToken(setCookie: "garbage; HttpOnly"))
    }

    func testEmptyValue() {
        XCTAssertNil(TokenUploderView.parseFishToken(setCookie: "jwt_token=; Path=/"))
    }

    func testMergedCookies() {
        XCTAssertEqual(
            TokenUploderView.parseFishToken(setCookie: "a=1; Path=/, jwt_token=abc; HttpOnly"), "abc")
    }

    func testSingleCookie() {
        XCTAssertEqual(
            TokenUploderView.parseFishToken(setCookie: "jwt_token=eyJ.a-b_c.d==; Path=/; HttpOnly"),
            "eyJ.a-b_c.d==")
    }

    func testOtherCookieOnlyIsNil() {
        XCTAssertNil(TokenUploderView.parseFishToken(setCookie: "session=xyz; Path=/"))
    }
}
