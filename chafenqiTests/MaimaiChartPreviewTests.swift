//
//  MaimaiChartPreviewTests.swift
//  chafenqiTests
//

import XCTest
import WebKit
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

// MARK: bundled player in a real WKWebView (file:// loading, chart scripts, WAV metadata)


private final class MessageCollector: NSObject, WKScriptMessageHandler {
    var onMessage: ((ChartPlayerMessage) -> Void)?
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if let msg = ChartPlayerMessage.parse(message.body) { onMessage?(msg) }
    }
}

final class MaimaiChartPlayerWebViewTests: XCTestCase {
    private var window: UIWindow?

    private func load(_ url: URL, dir: URL) -> ChartPlayerMessage? {
        let collector = MessageCollector()
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.userContentController.add(collector, name: "chartPlayer")
        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 390, height: 700), configuration: config)
        let window = UIWindow(frame: webView.frame)
        window.addSubview(webView)
        window.isHidden = false
        self.window = window

        let done = expectation(description: "player message")
        var received: ChartPlayerMessage?
        collector.onMessage = { msg in
            if received == nil { received = msg; done.fulfill() }
        }
        webView.loadFileURL(url, allowingReadAccessTo: dir)
        wait(for: [done], timeout: 20)
        webView.evaluateJavaScript("window.chartPlayer && window.chartPlayer.destroy()", completionHandler: nil)
        config.userContentController.removeScriptMessageHandler(forName: "chartPlayer")
        return received
    }

    private var playerDir: URL {
        Bundle.main.resourceURL!.appendingPathComponent("ChartPlayer", isDirectory: true)
    }

    func testBundledPlayerBecomesReadyWithSampleFallback() throws {
        // Real song id with no bundled chart: the debug entry falls back to the DX sample.
        let params = MaimaiChartPreviewParams(musicId: 11451, type: "DX", levelIndex: 2)
        let url = try XCTUnwrap(params.makeURL(playerDirectory: playerDir))
        XCTAssertEqual(load(url, dir: playerDir), .ready)
    }

    func testBundledPlayerReportsErrorWhenNoChartMatches() throws {
        var components = URLComponents(url: playerDir.appendingPathComponent("index.html"), resolvingAgainstBaseURL: false)!
        components.queryItems = [URLQueryItem(name: "musicId", value: "11451"),
                                 URLQueryItem(name: "type", value: "DX"),
                                 URLQueryItem(name: "levelIndex", value: "3")]
        let url = try XCTUnwrap(components.url)
        guard case .error(let text)? = load(url, dir: playerDir) else {
            return XCTFail("expected an error message")
        }
        XCTAssertEqual(text, "暂无该谱面的预览")
    }
}
