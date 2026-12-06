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

    func testURLAudioOffAddsAudioZero() throws {
        let dir = URL(fileURLWithPath: "/tmp/ChartPlayer", isDirectory: true)
        let params = MaimaiChartPreviewParams(musicId: 8, type: "DX", levelIndex: 4, remote: true, audio: false)
        let items = URLComponents(url: try XCTUnwrap(params.makeURL(playerDirectory: dir)), resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(items.first { $0.name == "audio" }?.value, "0")
        XCTAssertNil(items.first { $0.name == "fallback" })
    }

    func testURLAudioDefaultOmitsAudio() throws {
        let dir = URL(fileURLWithPath: "/tmp/ChartPlayer", isDirectory: true)
        let params = MaimaiChartPreviewParams(musicId: 8, type: "DX", levelIndex: 4, remote: true)
        XCTAssertTrue(params.audio)
        let items = URLComponents(url: try XCTUnwrap(params.makeURL(playerDirectory: dir)), resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertNil(items.first { $0.name == "audio" })
        XCTAssertNil(items.first { $0.name == "fallback" })
    }

    func testURLBenchAddsBenchAndDebug() throws {
        let dir = URL(fileURLWithPath: "/tmp/ChartPlayer", isDirectory: true)
        let params = MaimaiChartPreviewParams(musicId: 900002, type: "DX", levelIndex: 3, bench: true)
        let url = try XCTUnwrap(params.makeURL(playerDirectory: dir))
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(items.first { $0.name == "bench" }?.value, "1")
        XCTAssertEqual(items.first { $0.name == "debug" }?.value, "1")
    }

    func testURLBenchOffOmitsBench() throws {
        let dir = URL(fileURLWithPath: "/tmp/ChartPlayer", isDirectory: true)
        let params = MaimaiChartPreviewParams(musicId: 8, type: "DX", levelIndex: 4)
        let items = URLComponents(url: try XCTUnwrap(params.makeURL(playerDirectory: dir)), resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertNil(items.first { $0.name == "bench" })
        XCTAssertNil(items.first { $0.name == "scale" })
    }

    func testURLScalePassedThrough() throws {
        let dir = URL(fileURLWithPath: "/tmp/ChartPlayer", isDirectory: true)
        let params = MaimaiChartPreviewParams(musicId: 8, type: "DX", levelIndex: 4, scale: 1.5)
        let items = URLComponents(url: try XCTUnwrap(params.makeURL(playerDirectory: dir)), resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(items.first { $0.name == "scale" }?.value, "1.5")
    }

    // MARK: launch arguments

    func testLaunchArgumentsAbsentMeansNormalLaunch() {
        XCTAssertNil(chafenqiApp.chartPreviewBenchParams(arguments: ["app"]))
    }

    func testLaunchArgumentsBenchWithScale() {
        let p = chafenqiApp.chartPreviewBenchParams(arguments: ["app", "-chartPreviewBench", "-chartPreviewScale", "1.5"])
        XCTAssertEqual(p, MaimaiChartPreviewParams(musicId: 900002, type: "DX", levelIndex: 3, debug: true, bench: true, scale: 1.5))
        XCTAssertNil(chafenqiApp.chartPreviewBenchParams(arguments: ["-chartPreviewBench"])?.scale)
    }

    // MARK: messages

    func testParseBenchSerializesReportAsSortedJSONLine() {
        let body: [String: Any] = ["type": "bench", "report": ["b": 2, "a": ["z": 1.5, "y": [1, 2]], "pass": ["seekP95": true]]]
        XCTAssertEqual(ChartPlayerMessage.parse(body),
                       .bench("{\"a\":{\"y\":[1,2],\"z\":1.5},\"b\":2,\"pass\":{\"seekP95\":true}}"))
    }

    func testParseBenchWithoutReportIsInvalid() {
        XCTAssertNil(ChartPlayerMessage.parse(["type": "bench"]))
        XCTAssertNil(ChartPlayerMessage.parse(["type": "bench", "report": "text"]))
    }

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

    // MARK: dev server

    func testNormalizeDevServerURL() {
        XCTAssertNil(normalizeDevServerURL(""))
        XCTAssertNil(normalizeDevServerURL("   \n"))
        XCTAssertEqual(normalizeDevServerURL("192.168.1.2:5180")?.absoluteString, "http://192.168.1.2:5180/")
        XCTAssertEqual(normalizeDevServerURL(" http://192.168.1.2:5180/ ")?.absoluteString, "http://192.168.1.2:5180/")
        XCTAssertEqual(normalizeDevServerURL("https://host/sub")?.absoluteString, "https://host/sub/")
        XCTAssertNil(normalizeDevServerURL("ftp://x"))
        XCTAssertNil(normalizeDevServerURL("http://"))
    }

    func testDevServerURLKeepsQueryItems() throws {
        let base = try XCTUnwrap(normalizeDevServerURL("192.168.1.2:5180"))
        let params = MaimaiChartPreviewParams(musicId: 11451, type: "DX", levelIndex: 3, debug: true, remote: true)
        let url = try XCTUnwrap(params.makeURL(playerDirectory: base))
        XCTAssertEqual(url.scheme, "http")
        XCTAssertEqual(url.host, "192.168.1.2")
        XCTAssertEqual(url.port, 5180)
        XCTAssertEqual(url.path, "/index.html")
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let dict = Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
        XCTAssertEqual(dict["musicId"], "11451")
        XCTAssertEqual(dict["type"], "DX")
        XCTAssertEqual(dict["levelIndex"], "3")
        XCTAssertEqual(dict["debug"], "1")
        XCTAssertNil(dict["fallback"])
    }

    func testDevServerAudioPathInInjection() {
        XCTAssertEqual(chartPlayerDevAudioPath(musicId: 11451), "/__audio/11451")
        let source = MaimaiChartPreviewInjection.script(title: "t", musicId: 11451, type: "DX", levelIndex: 3,
                                                        audio: chartPlayerDevAudioPath(musicId: 11451), simai: "x")
        // JSONSerialization 会把 "/" 转义成 "\\/"，JS 里等价。
        XCTAssertTrue(source.replacingOccurrences(of: "\\/", with: "/").contains("\"/__audio/11451\""))
    }
}
