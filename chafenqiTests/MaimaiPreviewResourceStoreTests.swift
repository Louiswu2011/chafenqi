//
//  MaimaiPreviewResourceStoreTests.swift
//  chafenqiTests
//

import XCTest
import JavaScriptCore
@testable import chafenqi

private final class StubURLProtocol: URLProtocol {
    struct Response {
        var status = 200
        var headers: [String: String] = [:]
        var body = Data()
        var error: Error?
    }
    nonisolated(unsafe) static var handler: ((URLRequest) -> Response)?
    nonisolated(unsafe) static var requests: [URLRequest] = []

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        Self.requests.append(request)
        let r = Self.handler?(request) ?? Response(status: 500)
        if let e = r.error {
            client?.urlProtocol(self, didFailWithError: e)
            return
        }
        let resp = HTTPURLResponse(url: request.url!, statusCode: r.status, httpVersion: "HTTP/1.1", headerFields: r.headers)!
        client?.urlProtocol(self, didReceive: resp, cacheStoragePolicy: .notAllowed)
        // Deliver in two chunks so progress callbacks can be observed.
        let mid = r.body.count / 2
        client?.urlProtocol(self, didLoad: r.body.prefix(mid))
        client?.urlProtocol(self, didLoad: r.body.suffix(from: mid))
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

private final class Box<T>: @unchecked Sendable {
    var value: T
    init(_ v: T) { value = v }
}

final class MaimaiPreviewResourceStoreTests: XCTestCase {
    private var root: URL!
    private let base = URL(string: "http://example.test/api/resource/maimai/preview/")!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("preview-test-\(UUID().uuidString)", isDirectory: true)
        StubURLProtocol.handler = nil
        StubURLProtocol.requests = []
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    private func makeStore() -> MaimaiPreviewResourceStore {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubURLProtocol.self]
        return MaimaiPreviewResourceStore(session: URLSession(configuration: config), rootDirectory: root, baseURL: base)
    }

    // MARK: availability

    func testAvailabilityParsesAndQueriesLevels() async throws {
        StubURLProtocol.handler = { _ in
            .init(body: Data(#"{"version":"v1","charts":{"11234":{"levels":[2,3,4],"hasAudio":true},"8":{"levels":[3],"hasAudio":false}}}"#.utf8))
        }
        let a = try await makeStore().fetchAvailability()
        XCTAssertEqual(a.version, "v1")
        XCTAssertEqual(a.levels(musicId: 11234), [2, 3, 4])
        XCTAssertEqual(a.levels(musicId: 8), [3])
        XCTAssertNil(a.levels(musicId: 999))
        XCTAssertEqual(StubURLProtocol.requests.first?.url?.absoluteString, "http://example.test/api/resource/maimai/preview/availability")
    }

    func testAvailabilityIsCachedInMemoryAndRetriedAfterFailure() async throws {
        let store = makeStore()
        StubURLProtocol.handler = { _ in .init(body: Data("not json".utf8)) }
        do { _ = try await store.fetchAvailability(); XCTFail("expected throw") } catch {}
        StubURLProtocol.handler = { _ in .init(body: Data(#"{"version":"v1","charts":{}}"#.utf8)) }
        _ = try await store.fetchAvailability()
        _ = try await store.fetchAvailability()
        XCTAssertEqual(StubURLProtocol.requests.count, 2)
    }

    // MARK: chart text

    func testChartTextCachesAndRevalidatesWithETag() async throws {
        let store = makeStore()
        StubURLProtocol.handler = { _ in .init(headers: ["ETag": "\"abc\""], body: Data("&inote_3=(120){1}1,".utf8)) }
        let first = try await store.chartText(musicId: 11234)
        XCTAssertEqual(first, "&inote_3=(120){1}1,")
        XCTAssertNil(StubURLProtocol.requests[0].value(forHTTPHeaderField: "If-None-Match"))
        XCTAssertEqual(StubURLProtocol.requests[0].url?.lastPathComponent, "11234")

        StubURLProtocol.handler = { _ in .init(status: 304) }
        let second = try await store.chartText(musicId: 11234)
        XCTAssertEqual(second, first)
        XCTAssertEqual(StubURLProtocol.requests[1].value(forHTTPHeaderField: "If-None-Match"), "\"abc\"")
    }

    func testChartText404ThrowsNotFound() async {
        StubURLProtocol.handler = { _ in .init(status: 404) }
        do {
            _ = try await makeStore().chartText(musicId: 1)
            XCTFail("expected throw")
        } catch {
            XCTAssertEqual(error as? MaimaiPreviewError, .notFound)
        }
    }

    func testChartTextNetworkFailureFallsBackToCache() async throws {
        let store = makeStore()
        StubURLProtocol.handler = { _ in .init(headers: ["ETag": "\"e\""], body: Data("cached".utf8)) }
        _ = try await store.chartText(musicId: 5)
        StubURLProtocol.handler = { _ in .init(error: URLError(.notConnectedToInternet)) }
        let text = try await store.chartText(musicId: 5)
        XCTAssertEqual(text, "cached")
    }

    func testChartTextNetworkFailureWithoutCacheThrowsNetwork() async {
        StubURLProtocol.handler = { _ in .init(error: URLError(.notConnectedToInternet)) }
        do {
            _ = try await makeStore().chartText(musicId: 6)
            XCTFail("expected throw")
        } catch {
            XCTAssertEqual(error as? MaimaiPreviewError, .network)
        }
    }

    // MARK: audio

    func testAudioDownloadWritesMp3AndReportsProgress() async throws {
        let body = Data(repeating: 7, count: 1000)
        StubURLProtocol.handler = { _ in .init(headers: ["Content-Type": "audio/mpeg", "Content-Length": "1000"], body: body) }
        let seen = Box<[Double]>([])
        let url = try await makeStore().audioFile(musicId: 11234) { seen.value.append($0) }
        XCTAssertEqual(url.lastPathComponent, "11234.mp3")
        XCTAssertEqual(url.deletingLastPathComponent().lastPathComponent, "audio")
        XCTAssertEqual(try Data(contentsOf: url), body)
        XCTAssertEqual(seen.value.last, 1)
    }

    func testAudioAlreadyDownloadedSkipsNetwork() async throws {
        let store = makeStore()
        StubURLProtocol.handler = { _ in .init(headers: ["Content-Type": "audio/mpeg"], body: Data([1, 2, 3])) }
        let a = try await store.audioFile(musicId: 3) { _ in }
        StubURLProtocol.requests = []
        let b = try await store.audioFile(musicId: 3) { _ in }
        XCTAssertEqual(a, b)
        XCTAssertTrue(StubURLProtocol.requests.isEmpty)
    }

    func testAudioFailureLeavesNoPartialFile() async throws {
        StubURLProtocol.handler = { _ in .init(status: 500, headers: ["Content-Type": "audio/mpeg"], body: Data([1, 2, 3, 4])) }
        let store = makeStore()
        do { _ = try await store.audioFile(musicId: 9) { _ in }; XCTFail("expected throw") } catch {}
        let dir = root.appendingPathComponent("audio")
        let files = (try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []
        XCTAssertTrue(files.isEmpty, "found \(files)")
    }

    func testAudio404ThrowsNotFound() async {
        StubURLProtocol.handler = { _ in .init(status: 404) }
        do { _ = try await makeStore().audioFile(musicId: 9) { _ in }; XCTFail() } catch {
            XCTAssertEqual(error as? MaimaiPreviewError, .notFound)
        }
    }

    // MARK: injection script

    private func runInjection(simai: String, title: String) throws -> JSContext {
        let script = MaimaiChartPreviewInjection.script(title: title, musicId: 11234, type: "dx", levelIndex: 3,
                                                        audio: "../audio/11234.mp3", simai: simai)
        let ctx = try XCTUnwrap(JSContext())
        ctx.exceptionHandler = { _, e in XCTFail("js exception: \(String(describing: e))") }
        ctx.evaluateScript("var window = this;")
        ctx.evaluateScript(script)
        // Simulate the bundled charts/index.js overwriting the manifest.
        ctx.evaluateScript("window.__chartPlayerData.manifest = [{musicId: 900001, type: 'SD', levelIndex: 2, chart: 'x.js', audio: 'a.wav', title: 'Sample'}];")
        return ctx
    }

    func testInjectionSurvivesManifestOverwriteAndKeepsSimaiVerbatim() throws {
        let simai = "&title=\"Q\" \\ back\nline2 </script> 中文\r\n&inote_5=(120){4}1,2,\n"
        let ctx = try runInjection(simai: simai, title: "曲名 \"x\"")
        XCTAssertEqual(ctx.evaluateScript("window.__chartPlayerData.manifest[0].musicId").toInt32(), 11234)
        XCTAssertEqual(ctx.evaluateScript("window.__chartPlayerData.manifest[0].audio").toString(), "../audio/11234.mp3")
        XCTAssertEqual(ctx.evaluateScript("window.__chartPlayerData.manifest.length").toInt32(), 2)
        XCTAssertEqual(ctx.evaluateScript("window.__chartPlayerData.manifest[1].musicId").toInt32(), 900001)
        let chart = ctx.evaluateScript("window.__chartPlayerData.charts['11234-DX-3']")!
        XCTAssertEqual(chart.forProperty("simai").toString(), simai)
        XCTAssertEqual(chart.forProperty("title").toString(), "曲名 \"x\"")
        XCTAssertEqual(chart.forProperty("inote").toInt32(), 5)
        XCTAssertEqual(chart.forProperty("type").toString(), "DX")
        XCTAssertEqual(ctx.evaluateScript("window.__chartPlayerData.manifest[0].type").toString(), "DX")
    }

    // MARK: URL

    func testRemoteURLOmitsFallbackAndBundledKeepsIt() throws {
        let dir = URL(fileURLWithPath: "/tmp/p", isDirectory: true)
        let remote = MaimaiChartPreviewParams(musicId: 1, type: "DX", levelIndex: 3, remote: true)
        let items = URLComponents(url: try XCTUnwrap(remote.makeURL(playerDirectory: dir)), resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertNil(items.first { $0.name == "fallback" })
        XCTAssertEqual(items.first { $0.name == "musicId" }?.value, "1")
        let bundled = MaimaiChartPreviewParams(musicId: 1, type: "DX", levelIndex: 3)
        let items2 = URLComponents(url: try XCTUnwrap(bundled.makeURL(playerDirectory: dir)), resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(items2.first { $0.name == "fallback" }?.value, "sample")
    }

    func testRemoteLaunchArguments() {
        XCTAssertNil(chafenqiApp.chartPreviewRemoteParams(arguments: ["app"]))
        let p = chafenqiApp.chartPreviewRemoteParams(arguments: ["app", "-chartPreviewRemote", "11234", "DX", "3", "曲名"])
        XCTAssertEqual(p, MaimaiChartPreviewParams(musicId: 11234, type: "DX", levelIndex: 3, debug: true, remote: true, title: "曲名"))
        XCTAssertEqual(chafenqiApp.chartPreviewEntrySong(arguments: ["-chartPreviewEntry", "8", "SD", "T"])?.musicId, 8)
    }

    // MARK: player staging

    private func makeBundleDir(sha: String, marker: String) throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("bundle-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Data(#"{"version":"0","sha256":"\#(sha)"}"#.utf8).write(to: dir.appendingPathComponent("BUILD_INFO.json"))
        try Data(marker.utf8).write(to: dir.appendingPathComponent("index.html"))
        return dir
    }

    func testStagingCopiesOnceAndRecopiesWhenShaChanges() throws {
        let b1 = try makeBundleDir(sha: "aaa", marker: "v1")
        let b2 = try makeBundleDir(sha: "bbb", marker: "v2")
        defer { try? FileManager.default.removeItem(at: b1); try? FileManager.default.removeItem(at: b2) }

        let staged = try MaimaiPreviewResourceStore.stagePlayer(from: b1, into: root)
        XCTAssertEqual(staged.lastPathComponent, "player")
        let index = staged.appendingPathComponent("index.html")
        XCTAssertEqual(try String(contentsOf: index), "v1")

        // Same sha: not copied again (mutate the staged file and verify it survives).
        try Data("tampered".utf8).write(to: index)
        _ = try MaimaiPreviewResourceStore.stagePlayer(from: b1, into: root)
        XCTAssertEqual(try String(contentsOf: index), "tampered")

        // Different sha: wiped and recopied.
        _ = try MaimaiPreviewResourceStore.stagePlayer(from: b2, into: root)
        XCTAssertEqual(try String(contentsOf: index), "v2")
    }

    func testCancelledDownloadThrowsAndLeavesNoPartFile() async throws {
        final class Slow: URLProtocol, @unchecked Sendable {
            override class func canInit(with request: URLRequest) -> Bool { true }
            override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
            override func startLoading() {
                let resp = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1",
                                           headerFields: ["Content-Type": "audio/mpeg", "Content-Length": "1000000"])!
                client?.urlProtocol(self, didReceive: resp, cacheStoragePolicy: .notAllowed)
                client?.urlProtocol(self, didLoad: Data(repeating: 1, count: 200_000))
                // Never finishes: the test cancels.
            }
            override func stopLoading() {}
        }
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("cancel-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [Slow.self]
        let store = MaimaiPreviewResourceStore(session: URLSession(configuration: config), rootDirectory: root,
                                               supportDirectory: root, baseURL: URL(string: "http://example.test/p/")!)
        let task = Task { try await store.audioFile(musicId: 7) { _ in } }
        try await Task.sleep(nanoseconds: 300_000_000)
        task.cancel()
        do { _ = try await task.value; XCTFail("expected throw") }
        catch { XCTAssertTrue(error is CancellationError, "got \(error)") }
        let left = (try? FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent("audio").path)) ?? []
        XCTAssertTrue(left.isEmpty, "found \(left)")
    }
}
