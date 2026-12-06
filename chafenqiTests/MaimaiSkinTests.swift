//
//  MaimaiSkinTests.swift
//  chafenqiTests
//
//  皮肤包：最小 zip 读取器、清单与下载安装、暂存到播放器目录。
//

import XCTest
import CryptoKit
@testable import chafenqi

/// 由 /usr/bin/zip 生成：s.bin（stored，"stored-bytes\0\1"）+ d.txt（deflate，"hello deflate hello deflate\n" x200）。
private let realZipBase64 = "UEsDBAoAAAAAAMCIhl1/L1yEDgAAAA4AAAAFABwAcy5iaW5VVAkAA2cXFWtnFxVrdXgLAAEE9QEAAAQAAAAAc3RvcmVkLWJ5dGVzAAFQSwMEFAAAAAgAwIiGXebZFXYzAAAA4BUAAAUAHABkLnR4dFVUCQADZxcVa2cXFWt1eAsAAQT1AQAABAAAAADtybEJACAMALDdK3xNsNKh4OL/uHqCQ8aQjKrdZ6waJ3q+aumcc84555xzzjnnnHPu27tQSwECHgMKAAAAAADAiIZdfy9chA4AAAAOAAAABQAYAAAAAAAAAAAApIEAAAAAcy5iaW5VVAUAA2cXFWt1eAsAAQT1AQAABAAAAABQSwECHgMUAAAACADAiIZd5tkVdjMAAADgFQAABQAYAAAAAAABAAAApIFNAAAAZC50eHRVVAUAA2cXFWt1eAsAAQT1AQAABAAAAABQSwUGAAAAAAIAAgCWAAAAvwAAAAAA"

private final class SkinStubProtocol: URLProtocol {
    struct Response { var status = 200; var body = Data(); var error: Error? }
    nonisolated(unsafe) static var handler: ((URLRequest) -> Response)?
    nonisolated(unsafe) static var requests: [URLRequest] = []
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        Self.requests.append(request)
        let r = Self.handler?(request) ?? Response(status: 500)
        if let e = r.error { client?.urlProtocol(self, didFailWithError: e); return }
        let resp = HTTPURLResponse(url: request.url!, statusCode: r.status, httpVersion: "HTTP/1.1", headerFields: [:])!
        client?.urlProtocol(self, didReceive: resp, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: r.body)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

/// 手写 stored zip，可放任意文件名（用来测名字过滤）。
private func makeStoredZip(_ files: [(String, Data)]) -> Data {
    func u16(_ v: Int) -> [UInt8] { [UInt8(v & 0xff), UInt8((v >> 8) & 0xff)] }
    func u32(_ v: Int) -> [UInt8] { [UInt8(v & 0xff), UInt8((v >> 8) & 0xff), UInt8((v >> 16) & 0xff), UInt8((v >> 24) & 0xff)] }
    var out = [UInt8](); var central = [UInt8]()
    for (name, data) in files {
        let nameBytes = Array(name.utf8)
        let offset = out.count
        out += u32(0x04034b50) + u16(10) + u16(0) + u16(0) + u16(0) + u16(0) + u32(0) + u32(data.count) + u32(data.count)
            + u16(nameBytes.count) + u16(0) + nameBytes + [UInt8](data)
        central += u32(0x02014b50) + u16(20) + u16(10) + u16(0) + u16(0) + u16(0) + u16(0) + u32(0) + u32(data.count) + u32(data.count)
            + u16(nameBytes.count) + u16(0) + u16(0) + u16(0) + u16(0) + u32(0) + u32(offset) + nameBytes
    }
    let cdOffset = out.count
    out += central
    out += u32(0x06054b50) + u16(0) + u16(0) + u16(files.count) + u16(files.count) + u32(central.count) + u32(cdOffset) + u16(0)
    return Data(out)
}

private func sha256Hex(_ data: Data) -> String {
    SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
}

final class MaimaiSkinZipTests: XCTestCase {
    func testReadsStoredAndDeflateEntries() throws {
        let zip = try XCTUnwrap(Data(base64Encoded: realZipBase64))
        let entries = try MaimaiSkinZip.entries(in: zip)
        let byName = Dictionary(uniqueKeysWithValues: entries.map { ($0.name, $0.data) })
        XCTAssertEqual(Set(byName.keys), ["s.bin", "d.txt"])
        XCTAssertEqual(byName["s.bin"], Data("stored-bytes\0\u{1}".utf8))
        XCTAssertEqual(byName["d.txt"], Data(String(repeating: "hello deflate hello deflate\n", count: 200).utf8))
    }

    func testSkipsUnsafeAndDirectoryEntries() throws {
        let zip = makeStoredZip([
            ("ok.png", Data([1])), ("../x.png", Data([2])), ("dir/", Data()), ("a/b.png", Data([3])),
            ("bad name.png", Data([4])), ("..", Data([5])), ("README.md", Data([6])),
        ])
        let names = try MaimaiSkinZip.entries(in: zip).map(\.name)
        XCTAssertEqual(names, ["ok.png", "README.md"])
    }

    func testTruncatedAndGarbageThrowWithoutCrashing() throws {
        let zip = try XCTUnwrap(Data(base64Encoded: realZipBase64))
        for cut in [0, 10, zip.count / 2, zip.count - 5] {
            XCTAssertThrowsError(try MaimaiSkinZip.entries(in: zip.prefix(cut)), "cut=\(cut)")
        }
        XCTAssertThrowsError(try MaimaiSkinZip.entries(in: Data(repeating: 0x41, count: 200)))
        // Corrupt the deflate stream: must throw, not crash.
        var bad = zip
        if let r = bad.range(of: Data([0x50, 0x4b, 0x03, 0x04]), options: [], in: 40..<bad.count) {
            for i in (r.lowerBound + 60)..<(r.lowerBound + 90) { bad[i] = 0xff }
        }
        XCTAssertThrowsError(try MaimaiSkinZip.entries(in: bad))
    }
}

final class MaimaiSkinStoreTests: XCTestCase {
    private var root: URL!
    private var support: URL!
    private let base = URL(string: "http://example.test/api/resource/maimai/preview/")!

    override func setUpWithError() throws {
        let t = FileManager.default.temporaryDirectory
        root = t.appendingPathComponent("skin-root-\(UUID().uuidString)", isDirectory: true)
        support = t.appendingPathComponent("skin-support-\(UUID().uuidString)", isDirectory: true)
        SkinStubProtocol.handler = nil
        SkinStubProtocol.requests = []
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
        try? FileManager.default.removeItem(at: support)
    }

    private func makeStore() -> MaimaiPreviewResourceStore {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [SkinStubProtocol.self]
        return MaimaiPreviewResourceStore(session: URLSession(configuration: config), rootDirectory: root,
                                          supportDirectory: support, baseURL: base)
    }

    private var skinRoot: URL { support.appendingPathComponent("skin", isDirectory: true) }
    private let zip = makeStoredZip([("tap.png", Data([9, 9, 9])), ("README.md", Data("hi".utf8))])

    private func manifestJSON(version: String = "1.0.0", url: String = "/api/resource/maimai/preview/skin/1.0.0.zip",
                              size: Int? = nil, sha: String? = nil, min: String = "0.2.0") -> Data {
        let s = size ?? zip.count
        let h = sha ?? sha256Hex(zip)
        return Data(#"{"minPlayerVersion":"\#(min)","skin":{"version":"\#(version)","url":"\#(url)","size":\#(s),"sha256":"\#(h)"}}"#.utf8)
    }

    private func serve(manifest: Data, zip zipData: Data? = nil) {
        let z = zipData ?? zip
        SkinStubProtocol.handler = { req in
            if req.url!.path.hasSuffix("/manifest") { return .init(body: manifest) }
            if req.url!.path.hasSuffix(".zip") { return .init(body: z) }
            return .init(status: 404)
        }
    }

    private func zipRequests() -> [URLRequest] { SkinStubProtocol.requests.filter { $0.url!.path.hasSuffix(".zip") } }

    func testManifestParsesAndAllowsNullSkin() async throws {
        serve(manifest: manifestJSON())
        let m = try await makeStore().fetchManifest()
        XCTAssertEqual(m.minPlayerVersion, "0.2.0")
        XCTAssertEqual(m.skin?.version, "1.0.0")
        XCTAssertEqual(m.skin?.size, zip.count)
        SkinStubProtocol.handler = { _ in .init(body: Data(#"{"minPlayerVersion":"0.2.0","skin":null}"#.utf8)) }
        let n = try await makeStore().fetchManifest()
        XCTAssertNil(n.skin)
    }

    func testInstallsSkinAndSkipsZipWhenVersionUnchanged() async throws {
        serve(manifest: manifestJSON())
        let store = makeStore()
        let flag = Box2(false)
        let dir = await store.skinDirectory(onDownloading: { flag.v = true })
        XCTAssertEqual(dir?.lastPathComponent, "1.0.0")
        XCTAssertTrue(flag.v)
        XCTAssertEqual(try Data(contentsOf: XCTUnwrap(dir).appendingPathComponent("tap.png")), Data([9, 9, 9]))
        XCTAssertEqual(zipRequests().count, 1)
        // Absolute URL resolution: path from the manifest is rooted at the host.
        XCTAssertEqual(zipRequests()[0].url?.absoluteString, "http://example.test/api/resource/maimai/preview/skin/1.0.0.zip")

        let again = await makeStore().skinDirectory()
        XCTAssertEqual(again, dir)
        XCTAssertEqual(zipRequests().count, 1)
    }

    func testFullURLInManifestIsUsedAsIs() async throws {
        serve(manifest: manifestJSON(url: "https://cdn.example.test/skins/1.0.0.zip"))
        let dir = await makeStore().skinDirectory()
        XCTAssertNotNil(dir)
        XCTAssertEqual(zipRequests().first?.url?.absoluteString, "https://cdn.example.test/skins/1.0.0.zip")
    }

    func testShaMismatchInstallsNothingAndLeavesNoTemp() async throws {
        serve(manifest: manifestJSON(sha: String(repeating: "0", count: 64)))
        let dir = await makeStore().skinDirectory()
        XCTAssertNil(dir)
        let left = (try? FileManager.default.contentsOfDirectory(atPath: skinRoot.path)) ?? []
        XCTAssertTrue(left.isEmpty, "found \(left)")
    }

    func testSizeMismatchInstallsNothing() async throws {
        serve(manifest: manifestJSON(size: zip.count + 1))
        let dir = await makeStore().skinDirectory()
        XCTAssertNil(dir)
    }

    func testNewVersionReplacesOldDirectory() async throws {
        serve(manifest: manifestJSON(version: "1.0.0"))
        _ = await makeStore().skinDirectory()
        let zip2 = makeStoredZip([("tap.png", Data([7]))])
        serve(manifest: manifestJSON(version: "1.1.0", url: "/api/resource/maimai/preview/skin/1.1.0.zip", size: zip2.count, sha: sha256Hex(zip2)), zip: zip2)
        let dir = await makeStore().skinDirectory()
        XCTAssertEqual(dir?.lastPathComponent, "1.1.0")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: skinRoot.path), ["1.1.0"])
    }

    func testManifestFailureFallsBackToLatestLocalVersion() async throws {
        let fm = FileManager.default
        for v in ["1.2.0", "1.10.0", "1.9.0"] {
            try fm.createDirectory(at: skinRoot.appendingPathComponent(v), withIntermediateDirectories: true)
        }
        SkinStubProtocol.handler = { _ in .init(error: URLError(.notConnectedToInternet)) }
        let dir = await makeStore().skinDirectory()
        XCTAssertEqual(dir?.lastPathComponent, "1.10.0")
    }

    func testNoManifestAndNoLocalSkinReturnsNil() async throws {
        SkinStubProtocol.handler = { _ in .init(error: URLError(.notConnectedToInternet)) }
        let dir = await makeStore().skinDirectory()
        XCTAssertNil(dir)
    }

    func testZipDownloadFailureFallsBackToLocal() async throws {
        try FileManager.default.createDirectory(at: skinRoot.appendingPathComponent("0.9.0"), withIntermediateDirectories: true)
        SkinStubProtocol.handler = { req in
            req.url!.path.hasSuffix("/manifest") ? .init(body: self.manifestJSON()) : .init(status: 500)
        }
        let dir = await makeStore().skinDirectory()
        XCTAssertEqual(dir?.lastPathComponent, "0.9.0")
    }

    // MARK: staging

    private func makeBundleDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("bundle-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Data(#"{"version":"0","sha256":"aaa"}"#.utf8).write(to: dir.appendingPathComponent("BUILD_INFO.json"))
        try Data("x".utf8).write(to: dir.appendingPathComponent("index.html"))
        return dir
    }

    private func makeSkinDir(version: String, marker: String) throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("skinsrc-\(UUID().uuidString)", isDirectory: true)
            .appendingPathComponent(version, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Data(marker.utf8).write(to: dir.appendingPathComponent("tap.png"))
        return dir
    }

    func testStagingCopiesSkinOnceAndRecopiesOnVersionChange() throws {
        let bundle = try makeBundleDir()
        let s1 = try makeSkinDir(version: "1.0.0", marker: "one")
        let s2 = try makeSkinDir(version: "1.1.0", marker: "two")
        let player = try MaimaiPreviewResourceStore.stagePlayer(from: bundle, into: root, skinDirectory: s1)
        let tap = player.appendingPathComponent("skin/tap.png")
        XCTAssertEqual(try String(contentsOf: tap), "one")

        try Data("tampered".utf8).write(to: tap)
        _ = try MaimaiPreviewResourceStore.stagePlayer(from: bundle, into: root, skinDirectory: s1)
        XCTAssertEqual(try String(contentsOf: tap), "tampered")

        _ = try MaimaiPreviewResourceStore.stagePlayer(from: bundle, into: root, skinDirectory: s2)
        XCTAssertEqual(try String(contentsOf: tap), "two")
    }

    func testStagingWithoutSkinKeepsPlayerWithoutSkinFolder() throws {
        let bundle = try makeBundleDir()
        let player = try MaimaiPreviewResourceStore.stagePlayer(from: bundle, into: root, skinDirectory: nil)
        XCTAssertFalse(FileManager.default.fileExists(atPath: player.appendingPathComponent("skin").path))
    }
}

private final class Box2<T>: @unchecked Sendable { var v: T; init(_ v: T) { self.v = v } }
