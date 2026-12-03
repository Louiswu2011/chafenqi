//
//  TeamSearchTests.swift
//  chafenqiTests
//

import XCTest
@testable import chafenqi

final class TeamSearchTests: XCTestCase {
    private func teamJSON(teamCode: String? = "AbC12345", includeTeamCode: Bool = true) -> Data {
        var fields: [String] = [
            "\"id\": 7", "\"displayName\": \"Team\"", "\"nameLastModifiedAt\": 1",
            "\"leaderUserId\": 3", "\"style\": \"s\"", "\"remarks\": \"r\"", "\"promotable\": false",
            "\"lastMonthActivityPoints\": 0", "\"currentActivityPoints\": 0", "\"courseName\": \"\"",
            "\"courseTrack1\": \"\"", "\"courseTrack2\": \"\"", "\"courseTrack3\": \"\"", "\"courseHealth\": 0",
            "\"coursePrimaryErrorPenalty\": 0", "\"courseSecondaryErrorPenalty\": 0",
            "\"courseTertiaryErrorPenalty\": 0", "\"courseLastModifiedAt\": 0", "\"pinnedMessageId\": null",
            "\"createdAt\": 1", "\"lastActivityAt\": 2"
        ]
        if includeTeamCode {
            fields.append("\"teamCode\": " + (teamCode.map { "\"\($0)\"" } ?? "null"))
        }
        return Data(("{" + fields.joined(separator: ",") + "}").utf8)
    }

    private func response(_ code: Int) throws -> URLResponse {
        let url = try XCTUnwrap(URL(string: "http://localhost/test"))
        return try XCTUnwrap(HTTPURLResponse(url: url, statusCode: code, httpVersion: nil, headerFields: nil))
    }

    // MARK: decoding

    func testDecodeWithTeamCode() throws {
        let info = try JSONDecoder().decode(TeamBasicInfo.self, from: teamJSON())
        XCTAssertEqual(info.teamCode, "AbC12345")
        XCTAssertEqual(info.id, 7)
    }

    func testDecodeMissingTeamCode() throws {
        let info = try JSONDecoder().decode(TeamBasicInfo.self, from: teamJSON(includeTeamCode: false))
        XCTAssertEqual(info.teamCode, "")
        XCTAssertEqual(info.displayName, "Team")
    }

    func testDecodeNullTeamCode() throws {
        let info = try JSONDecoder().decode(TeamBasicInfo.self, from: teamJSON(teamCode: nil))
        XCTAssertEqual(info.teamCode, "")
    }

    // MARK: response parsing

    func testParse200Valid() throws {
        let result = CFQTeamServer.parseSearchResponse(data: teamJSON(), response: try response(200))
        guard case .found(let info) = result else { return XCTFail("got \(result)") }
        XCTAssertEqual(info.id, 7)
    }

    func testParse200InvalidJSON() throws {
        let result = CFQTeamServer.parseSearchResponse(data: Data("oops".utf8), response: try response(200))
        guard case .failure = result else { return XCTFail("got \(result)") }
    }

    func testParse404WithText() throws {
        let result = CFQTeamServer.parseSearchResponse(data: Data("未找到团队信息".utf8), response: try response(404))
        guard case .notFound = result else { return XCTFail("got \(result)") }
    }

    func testParse404EmptyBody() throws {
        let result = CFQTeamServer.parseSearchResponse(data: Data(), response: try response(404))
        guard case .notFound = result else { return XCTFail("got \(result)") }
    }

    func testParse500() throws {
        let result = CFQTeamServer.parseSearchResponse(data: Data(), response: try response(500))
        guard case .failure(let reason) = result else { return XCTFail("got \(result)") }
        XCTAssertTrue(reason.contains("500"))
    }

    // MARK: path

    func testPathTrimsWhitespace() {
        XCTAssertEqual(CFQTeamServer.searchPath(game: 0, teamCode: "  AbC12345\n"), "chunithm/code/AbC12345")
        XCTAssertEqual(CFQTeamServer.searchPath(game: 1, teamCode: "AbC12345"), "maimai/code/AbC12345")
    }

    func testPathEncodesSpecialCharacters() throws {
        let path = try XCTUnwrap(CFQTeamServer.searchPath(game: 0, teamCode: "a/b?c#d"))
        XCTAssertEqual(path, "chunithm/code/a%2Fb%3Fc%23d")
        let url = try XCTUnwrap(URLComponents(string: "http://localhost/api/team/" + path))
        XCTAssertNil(url.query)
        XCTAssertNil(url.fragment)
        XCTAssertEqual(url.percentEncodedPath.split(separator: "/").count, 5)
    }

    func testPathEmptyCodeIsNil() {
        XCTAssertNil(CFQTeamServer.searchPath(game: 0, teamCode: "   "))
    }
}
