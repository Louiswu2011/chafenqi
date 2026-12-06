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

    @Test func cacheSizeAndClearCoverBothCategoriesAndMemory() async throws {
        let fixture = try ImageCacheFixture()
        let cache = BinaryImageCache(directory: fixture.cacheDirectory)
        let controller = CacheController(cache: cache, legacyDirectory: fixture.directory)
        let coverURL = URL(string: "https://example.com/cache/1.png")!
        let coverPNG = ImageCacheFixture.png()
        let chartPNG = ImageCacheFixture.png(width: 8, height: 4)
        let downloads = ImageDownloadCounter()
        let covers = CoverImageStore(cache: cache) { _ in
            _ = await downloads.record()
            return coverPNG
        }
        try fixture.seed(chartPNG, at: cache.fileURL(for: coverURL, category: .charts))

        #expect(await covers.image(for: coverURL) != nil)
        #expect(await cache.byteCount() == Int64(coverPNG.count + chartPNG.count))
        #expect(await controller.getCacheSize() != "0 KB")
        await controller.clearCache()
        #expect(await controller.getCacheSize() == "0 KB")
        #expect(await cache.byteCount() == 0)

        #expect(await covers.image(for: coverURL) != nil)
        #expect(await downloads.count == 2)
        #expect(await cache.byteCount() == Int64(coverPNG.count))
    }

    @Test func cacheEvictsLeastRecentAcrossCategoriesAndCountsMemoryHits() async throws {
        let fixture = try ImageCacheFixture()
        let png = ImageCacheFixture.png()
        let cache = BinaryImageCache(directory: fixture.cacheDirectory, byteLimit: Int64(png.count * 2))
        let oldChart = URL(string: "https://example.com/chart/old?diff=1")!
        let cover = URL(string: "https://example.com/cover/1.png")!
        let newCover = URL(string: "https://example.com/cover/2.png")!
        let chartFile = cache.fileURL(for: oldChart, category: .charts)
        let coverFile = cache.fileURL(for: cover, category: .covers)
        let initialDate = Date(timeIntervalSince1970: 1_000)
        try fixture.seed(png, at: coverFile, date: initialDate)
        try fixture.seed(png, at: chartFile, date: initialDate.addingTimeInterval(10))
        let store = CoverImageStore(cache: cache) { _ in png }
        #expect(await store.image(for: cover) != nil)

        // Make the next cover hit older on disk, then verify a memory hit refreshes it.
        try FileManager.default.setAttributes([.modificationDate: initialDate], ofItemAtPath: coverFile.path)
        #expect(store.cachedImage(for: cover) != nil)
        _ = await cache.byteCount() // Flushes the pending memory access before reopening.
        let touched = try coverFile.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
        #expect(try #require(touched) > initialDate.addingTimeInterval(10))

        // Reopen from disk to verify the recent access survives relaunch.
        let reopened = BinaryImageCache(directory: fixture.cacheDirectory, byteLimit: Int64(png.count * 2))
        let reopenedStore = CoverImageStore(cache: reopened) { _ in png }
        #expect(await reopenedStore.image(for: newCover) != nil)
        #expect(FileManager.default.fileExists(atPath: chartFile.path) == false)
        #expect(FileManager.default.fileExists(atPath: coverFile.path))
        #expect(await reopened.byteCount() == Int64(png.count * 2))
    }

    @Test func oversizedCacheEntryStillLoadsAndPurgedDirectoryRecreates() async throws {
        let fixture = try ImageCacheFixture()
        let png = ImageCacheFixture.png()
        let largePNG = ImageCacheFixture.png(width: 128, height: 128)
        try #require(largePNG.count > png.count)
        let cache = BinaryImageCache(directory: fixture.cacheDirectory, byteLimit: Int64(png.count))
        let largeURL = URL(string: "https://example.com/large.png")!
        let smallURL = URL(string: "https://example.com/small.png")!
        let freshURL = URL(string: "https://example.com/fresh.png")!
        let store = CoverImageStore(cache: cache) { url in url == largeURL ? largePNG : png }

        #expect(await store.image(for: largeURL) != nil)
        #expect(await cache.byteCount() == 0)
        #expect(await store.image(for: smallURL) != nil)
        try FileManager.default.removeItem(at: fixture.cacheDirectory)
        #expect(await store.image(for: freshURL) != nil)
        #expect(await cache.byteCount() == Int64(png.count))
        #expect(FileManager.default.fileExists(atPath: cache.fileURL(for: freshURL, category: .covers).path))
    }

    @Test func legacyCleanupIsRepeatableAndWidgetImagesRemainReadableOffline() async throws {
        let fixture = try ImageCacheFixture()
        let cache = BinaryImageCache(directory: fixture.cacheDirectory)
        let controller = CacheController(cache: cache, legacyDirectory: fixture.directory)
        let files = FileManager.default
        let sqliteNames = ["ImageCache.sqlite", "ImageCache.sqlite-wal", "ImageCache.sqlite-shm"]
        for name in sqliteNames {
            try Data([1, 2, 3]).write(to: fixture.directory.appendingPathComponent(name))
        }
        let unrelated = fixture.directory.appendingPathComponent("ImageCache.sqlite-backup")
        try Data().write(to: unrelated)

        let widgetStore = fixture.directory.appendingPathComponent("WidgetData.sqlite")
        let widget = WidgetDataController(storeURL: widgetStore)
        let png = ImageCacheFixture.png()
        var data = WidgetData(username: "offline", isPremium: true)
        data.maiCover = png
        data.chuCover = png
        data.maiBg = png
        data.chuBg = png
        data.maiChar = png
        data.chuChar = png
        try widget.save(data: data)
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("offline", forKey: "currentUser")

        await controller.removeLegacyCache()
        await controller.removeLegacyCache()
        await controller.clearCache()
        for name in sqliteNames {
            #expect(files.fileExists(atPath: fixture.directory.appendingPathComponent(name).path) == false)
        }
        #expect(files.fileExists(atPath: unrelated.path))

        let reopened = WidgetDataController(storeURL: widgetStore)
        let snapshot = UserInfoFetcher.loadSnapshot(defaults: defaults, controller: reopened)
        #expect([snapshot.maiCover, snapshot.chuCover, snapshot.maiBg, snapshot.chuBg, snapshot.maiChar, snapshot.chuChar]
                    == Array(repeating: png, count: 6))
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

    @Test func sha256StringMatchesStandardDigests() {
        #expect("".sha256String == "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
        #expect("hello".sha256String == "2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824")
        #expect("查分器".sha256String == "6179bf0bc47fe493a2aa77568838028023637e637da32fe2e1de98f393fa03c9")
    }
}
