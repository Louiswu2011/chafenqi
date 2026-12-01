//
//  ServerErrorTests.swift
//  chafenqiTests
//

import XCTest
@testable import chafenqi

final class ServerErrorTests: XCTestCase {
    private func response(_ code: Int) throws -> URLResponse {
        let url = try XCTUnwrap(URL(string: "http://localhost/test"))
        return try XCTUnwrap(HTTPURLResponse(url: url, statusCode: code, httpVersion: nil, headerFields: nil))
    }

    func testHtmlErrorPageThrowsUnexpectedStatus() throws {
        let body = Data("<html><body>Bad Gateway</body></html>".utf8)
        let resp = try response(502)
        XCTAssertThrowsError(try CFQServer.throwByCode(data: body, response: resp)) { error in
            guard case CFQServerError.unexpectedStatus(let code, _) = error else {
                return XCTFail("unexpected error \(error)")
            }
            XCTAssertEqual(code, 502)
            XCTAssertEqual(String(describing: error), "服务器错误（HTTP 502）")
        }
    }

    func testOkDoesNotThrow() throws {
        XCTAssertNoThrow(try CFQServer.throwByCode(data: Data("token".utf8), response: try response(200)))
    }

    func testKnownCodeStillMapsToKnownError() throws {
        XCTAssertThrowsError(try CFQServer.throwByCode(data: Data("INVALID".utf8), response: try response(401))) { error in
            guard case CFQServerError.InvalidTokenError = error else {
                return XCTFail("unexpected error \(error)")
            }
        }
    }

    func testEmptyBodyStillInvalidParameter() throws {
        XCTAssertThrowsError(try CFQServer.throwByCode(data: Data(), response: try response(400))) { error in
            guard case CFQServerError.InvalidParameterError = error else {
                return XCTFail("unexpected error \(error)")
            }
        }
    }

    func testChineseMessageIsUsedAsDescription() throws {
        let body = Data("兑换码已被使用".utf8)
        XCTAssertThrowsError(try CFQServer.throwByCode(data: body, response: try response(404))) { error in
            guard case CFQServerError.unexpectedStatus(let code, let message) = error else {
                return XCTFail("unexpected error \(error)")
            }
            XCTAssertEqual(code, 404)
            XCTAssertEqual(message, "兑换码已被使用")
            XCTAssertEqual(String(describing: error), "兑换码已被使用")
        }
    }

    func testShouldRefresh() {
        XCTAssertFalse(CFQPersistentData.shouldRefresh(localVersion: "1", remoteVersion: nil))
        XCTAssertFalse(CFQPersistentData.shouldRefresh(localVersion: "1", remoteVersion: "1"))
        XCTAssertTrue(CFQPersistentData.shouldRefresh(localVersion: "1", remoteVersion: "2"))
        XCTAssertTrue(CFQPersistentData.shouldRefresh(localVersion: "", remoteVersion: "2"))
    }
}
