//
//  MaimaiChartPreviewTests.swift
//  chafenqiTests
//

import XCTest
@testable import chafenqi

final class MaimaiChartPreviewTests: XCTestCase {

    // MARK: type mapping

    func testTypeMappingKnownValues() {
        XCTAssertEqual(MaimaiChartPreviewParams.playerType(from: "SD"), "SD")
        XCTAssertEqual(MaimaiChartPreviewParams.playerType(from: "DX"), "DX")
        XCTAssertEqual(MaimaiChartPreviewParams.playerType(from: "standard"), "SD")
        XCTAssertEqual(MaimaiChartPreviewParams.playerType(from: "Standard"), "SD")
        XCTAssertEqual(MaimaiChartPreviewParams.playerType(from: "std"), "SD")
        XCTAssertEqual(MaimaiChartPreviewParams.playerType(from: "dx"), "DX")
        XCTAssertEqual(MaimaiChartPreviewParams.playerType(from: " DX "), "DX")
    }

    func testTypeMappingUnknownFallsBackToSD() {
        XCTAssertEqual(MaimaiChartPreviewParams.playerType(from: ""), "SD")
        XCTAssertEqual(MaimaiChartPreviewParams.playerType(from: "utage"), "SD")
    }

    // MARK: URL

    func testURLContainsAllQueryItems() throws {
        let dir = URL(fileURLWithPath: "/tmp/ChartPlayer", isDirectory: true)
        let params = MaimaiChartPreviewParams(musicId: 11234, type: "standard", levelIndex: 3, debug: true)
        let url = try XCTUnwrap(params.makeURL(playerDirectory: dir))
        XCTAssertTrue(url.isFileURL)
        XCTAssertEqual(url.lastPathComponent, "index.html")
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let dict = Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
        XCTAssertEqual(dict["musicId"], "11234")
        XCTAssertEqual(dict["type"], "SD")
        XCTAssertEqual(dict["levelIndex"], "3")
        XCTAssertEqual(dict["fallback"], "sample")
        XCTAssertEqual(dict["debug"], "1")
    }

    func testURLDebugOffOmitsDebug() throws {
        let dir = URL(fileURLWithPath: "/tmp/ChartPlayer", isDirectory: true)
        let params = MaimaiChartPreviewParams(musicId: 8, type: "DX", levelIndex: 4, debug: false)
        let url = try XCTUnwrap(params.makeURL(playerDirectory: dir))
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertNil(items.first { $0.name == "debug" })
        XCTAssertEqual(items.first { $0.name == "type" }?.value, "DX")
    }

    // MARK: messages

    func testParseReady() {
        XCTAssertEqual(ChartPlayerMessage.parse(["type": "ready"]), .ready)
    }

    func testParseErrorWithMessage() {
        XCTAssertEqual(ChartPlayerMessage.parse(["type": "error", "message": "暂无该谱面的预览"]), .error("暂无该谱面的预览"))
    }

    func testParseErrorWithoutMessageHasDefault() {
        guard case .error(let text)? = ChartPlayerMessage.parse(["type": "error"]) else {
            return XCTFail("expected error")
        }
        XCTAssertFalse(text.isEmpty)
    }

    func testParseClose() {
        XCTAssertEqual(ChartPlayerMessage.parse(["type": "close"]), .close)
    }

    func testParseInvalid() {
        XCTAssertNil(ChartPlayerMessage.parse(["type": "unknown"]))
        XCTAssertNil(ChartPlayerMessage.parse("close"))
        XCTAssertNil(ChartPlayerMessage.parse(["foo": "bar"]))
        XCTAssertNil(ChartPlayerMessage.parse(NSNull()))
    }
}
