import SwiftUI
import Testing
@testable import chafenqi

@MainActor
struct MiscAuditTests {
    @Test func teamActivityTreatsUserContentAsLiteralText() {
        let nickname = "[点我](https://example.com)"
        let activity = "**第一名**"
        let expected = Text(verbatim: nickname).bold() + Text(verbatim: " " + activity)
        #expect(TeamActivityEntryView.activityText(nickname: nickname, activity: activity) == expected)
    }

    @Test func cacheSizeIncludesSQLiteSidecarsWhenPresent() throws {
        let files = FileManager.default
        let directory = files.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try files.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: directory) }

        let store = directory.appendingPathComponent("ImageCache.sqlite")
        try Data(count: 13).write(to: store)
        #expect(try CacheController.cacheByteCount(storeURLs: [store]) == 13)

        let wal = directory.appendingPathComponent("ImageCache.sqlite-wal")
        let shm = directory.appendingPathComponent("ImageCache.sqlite-shm")
        try Data(count: 21).write(to: wal)
        try Data(count: 34).write(to: shm)
        #expect(try CacheController.cacheByteCount(storeURLs: [store]) == 68)
        try files.removeItem(at: wal)
        #expect(try CacheController.cacheByteCount(storeURLs: [store]) == 47)
    }

    @Test func duplicateHomeModulesHaveUniqueIdentitiesThatSurviveReordering() {
        let original = HomeModuleRow.rows(from: "最近动态|排行榜|最近动态")
        let reordered = HomeModuleRow.rows(from: "最近动态|最近动态|排行榜")
        #expect(Set(original.map(\.id)).count == 3)
        #expect(original.map(\.id) == [reordered[0].id, reordered[2].id, reordered[1].id])
    }

    @Test func teamResponseReplacesInvalidUTF8() {
        #expect(CFQTeamServer.decodeTextResponse(Data("操作成功".utf8)) == "操作成功")
        #expect(CFQTeamServer.decodeTextResponse(Data([0x61, 0xff, 0x62])) == "a\u{fffd}b")
    }

    @Test func newWidgetColorsConvertToSRGBWithAlpha() throws {
        let gray = CGColor(gray: 0.4, alpha: 0.3)
        let grayRGBA = try #require(WidgetData.Customization.rgba(from: gray))
        try #require(grayRGBA.count == 4)
        #expect(abs(grayRGBA[0] - grayRGBA[1]) < 0.001)
        #expect(abs(grayRGBA[1] - grayRGBA[2]) < 0.001)
        #expect(abs(grayRGBA[3] - 0.3) < 0.001)

        let p3 = try #require(CGColorSpace(name: CGColorSpace.displayP3))
        let sRGB = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let wideColor = try #require(CGColor(colorSpace: p3, components: [0.7, 0.45, 0.3, 0.4]))
        let expected = try #require(wideColor.converted(to: sRGB, intent: .defaultIntent, options: nil)?.components)
        #expect(WidgetData.Customization.rgba(from: wideColor) == expected)
        #expect(expected != wideColor.components)
    }

    @Test func storedWidgetColorsPreserveRGBAAndLegacyGrayAndSkipIncompleteRows() {
        let rgba: [CGFloat] = [0.1, 0.2, 0.3, 0.4]
        let gray: [CGFloat] = [0.5, 0.7]
        let saved = [[], rgba, [0.2], gray, [0.1, 0.2, 0.3]]
        #expect(WidgetData.Customization.normalizedRGBA(saved) == [rgba, [0.5, 0.5, 0.5, 0.7]])
        #expect(WidgetData.Customization.normalizedRGBA([]).isEmpty)
        #expect(WidgetData.Customization.normalizedRGBA(nil).isEmpty)
    }

    @Test(arguments: [("123\n", 200, 123), ("83", 200, 83),
                     ("123", 503, nil), ("invalid", 200, nil), ("-1", 200, nil)] as [(String, Int, Int?)])
    func buildCheckValidatesHTTPAndResponse(body: String, code: Int, expected: Int?) async throws {
        let latest = await CFQServer.Stats.latestIOSBuild { url in
            #expect(url.path.hasSuffix("/api/stat/version/app/ios"))
            let response = try #require(HTTPURLResponse(url: url, statusCode: code, httpVersion: nil, headerFields: nil))
            return (Data(body.utf8), response)
        }
        #expect(latest == expected)
    }

    @Test func buildCheckRejectsNonHTTPResponseAndTransportFailure() async {
        let nonHTTP = await CFQServer.Stats.latestIOSBuild { url in
            (Data("123".utf8), URLResponse(url: url, mimeType: "text/plain", expectedContentLength: 3, textEncodingName: nil))
        }
        #expect(nonHTTP == nil)
        let failing = await CFQServer.Stats.latestIOSBuild { _ in throw URLError(.notConnectedToInternet) }
        #expect(failing == nil)
    }
}
