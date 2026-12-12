import Testing
import UIKit
@testable import chafenqi

final class ImageCacheFixture {
    let directory: URL
    let cacheDirectory: URL

    init() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        cacheDirectory = directory.appendingPathComponent("images", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    deinit {
        try? FileManager.default.removeItem(at: directory)
    }

    static func png(width: Int = 4, height: Int = 2) -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).pngData { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    func seed(_ data: Data, at file: URL, date: Date = Date()) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: file)
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: file.path)
    }
}

actor ImageDownloadCounter {
    private(set) var count = 0

    func record() -> Int {
        count += 1
        return count
    }
}

actor ImageDownloadGate {
    private var download: CheckedContinuation<Void, Never>?
    private var observer: CheckedContinuation<Void, Never>?

    func pause() async {
        await withCheckedContinuation { continuation in
            download = continuation
            observer?.resume()
            observer = nil
        }
    }

    func waitUntilPaused() async {
        if download != nil { return }
        await withCheckedContinuation { observer = $0 }
    }

    func resume() {
        download?.resume()
        download = nil
    }
}

struct CoverImageStoreTests {
    private let url = URL(string: "https://example.com/cover/1.png")!

    @Test func concurrentRequestsDownloadOnce() async throws {
        let fixture = try ImageCacheFixture()
        let cache = BinaryImageCache(directory: fixture.cacheDirectory)
        let counter = ImageDownloadCounter()
        let png = ImageCacheFixture.png()
        let store = CoverImageStore(cache: cache) { _ in
            _ = await counter.record()
            try await Task.sleep(nanoseconds: 100_000_000)
            return png
        }

        let hits = await withTaskGroup(of: Bool.self) { group in
            for _ in 0..<5 { group.addTask { await store.image(for: url) != nil } }
            return await group.reduce(0) { $0 + ($1 ? 1 : 0) }
        }
        #expect(hits == 5)
        #expect(await counter.count == 1)
        #expect(await cache.byteCount() == Int64(png.count))
    }

    @Test func memoryHitAndNewStoreDiskHitSkipDownload() async throws {
        let fixture = try ImageCacheFixture()
        let cache = BinaryImageCache(directory: fixture.cacheDirectory)
        let png = ImageCacheFixture.png()
        let counter = ImageDownloadCounter()
        let store = CoverImageStore(cache: cache) { _ in
            _ = await counter.record()
            return png
        }
        #expect(await store.storedImage(for: url) == nil)
        #expect(await counter.count == 0)
        #expect(await store.image(for: url) != nil)

        let second = CoverImageStore(cache: BinaryImageCache(directory: fixture.cacheDirectory)) { _ in
            throw URLError(.notConnectedToInternet)
        }
        #expect(await second.image(for: url) != nil)

        try FileManager.default.removeItem(at: cache.fileURL(for: url, category: .covers))
        #expect(store.cachedImage(for: url) != nil)
        #expect(await store.storedImage(for: url) != nil)
        #expect(await store.image(for: url) != nil)
        #expect(await counter.count == 1)
    }

    @Test func corruptDiskEntryIsRemovedAndDownloadFailureCanRetry() async throws {
        let fixture = try ImageCacheFixture()
        let cache = BinaryImageCache(directory: fixture.cacheDirectory)
        let file = cache.fileURL(for: url, category: .covers)
        try fixture.seed(Data([1, 2, 3]), at: file)
        let counter = ImageDownloadCounter()
        let png = ImageCacheFixture.png()
        let store = CoverImageStore(cache: cache) { _ in
            if await counter.record() == 1 { throw URLError(.notConnectedToInternet) }
            return png
        }

        #expect(await store.image(for: url) == nil)
        #expect(FileManager.default.fileExists(atPath: file.path) == false)
        #expect(await store.image(for: url) != nil)
        #expect(await counter.count == 2)
        #expect(try Data(contentsOf: file) == png)
    }

    @Test func undecodableDownloadIsNotStored() async throws {
        let fixture = try ImageCacheFixture()
        let cache = BinaryImageCache(directory: fixture.cacheDirectory)
        let store = CoverImageStore(cache: cache) { _ in Data([1, 2, 3]) }

        #expect(await store.image(for: url) == nil)
        #expect(await cache.byteCount() == 0)
    }

    @Test(.timeLimit(.minutes(1)))
    func clearPreventsOldCoverFromOverwritingNewFlight() async throws {
        let fixture = try ImageCacheFixture()
        let cache = BinaryImageCache(directory: fixture.cacheDirectory)
        let gate = ImageDownloadGate()
        let counter = ImageDownloadCounter()
        let oldPNG = ImageCacheFixture.png()
        let newPNG = ImageCacheFixture.png(width: 7, height: 3)
        let store = CoverImageStore(cache: cache) { _ in
            if await counter.record() == 1 {
                await gate.pause()
                return oldPNG
            }
            return newPNG
        }

        let old = Task { await store.image(for: url) }
        await gate.waitUntilPaused()
        await CacheController(cache: cache, legacyDirectory: fixture.directory).clearCache()

        let current = Task { await store.image(for: url) }
        await gate.resume()
        _ = await old.value

        #expect(await current.value?.size == CGSize(width: 7, height: 3))
        #expect(await counter.count == 2)
        #expect(await store.image(for: url)?.size == CGSize(width: 7, height: 3))
        #expect(try Data(contentsOf: cache.fileURL(for: url, category: .covers)) == newPNG)
    }
}

// MARK: - Batch 7 (X1 / RP6)

struct CoverThumbnailTests {
    private let url = URL(string: "https://example.com/cover/thumb.png")!

    private func pixelSize(_ image: UIImage) -> CGSize {
        CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
    }

    @Test func downsampleNeverExceedsTargetPixels() throws {
        let png = ImageCacheFixture.png(width: 600, height: 400)
        let thumb = try #require(CoverImageStore.downsample(data: png, maxPixelSize: 80))
        let size = pixelSize(thumb)
        #expect(max(size.width, size.height) <= 80)
        #expect(max(size.width, size.height) > 40)
        #expect(CoverImageStore.downsample(data: Data([1, 2, 3]), maxPixelSize: 80) == nil)
    }

    @Test func thumbnailIsDownsampledCachedAndKeepsDiskCopyIntact() async throws {
        let fixture = try ImageCacheFixture()
        let cache = BinaryImageCache(directory: fixture.cacheDirectory)
        let counter = ImageDownloadCounter()
        let png = ImageCacheFixture.png(width: 500, height: 500)
        let store = CoverImageStore(cache: cache) { _ in
            _ = await counter.record()
            return png
        }
        #expect(store.cachedThumbnail(for: url, maxPixelSize: 90) == nil)
        let thumb = try #require(await store.thumbnail(for: url, maxPixelSize: 90))
        #expect(max(pixelSize(thumb).width, pixelSize(thumb).height) <= 90)
        #expect(store.cachedThumbnail(for: url, maxPixelSize: 90) != nil)
        // The full image on disk is unchanged, and a second size reuses it without downloading.
        #expect(try Data(contentsOf: cache.fileURL(for: url, category: .covers)) == png)
        let bigger = try #require(await store.thumbnail(for: url, maxPixelSize: 200))
        #expect(max(pixelSize(bigger).width, pixelSize(bigger).height) <= 200)
        #expect(await counter.count == 1)
    }

    @Test func thumbnailOfFailedDownloadIsNil() async throws {
        let fixture = try ImageCacheFixture()
        let store = CoverImageStore(cache: BinaryImageCache(directory: fixture.cacheDirectory)) { _ in
            throw URLError(.notConnectedToInternet)
        }
        #expect(await store.thumbnail(for: url, maxPixelSize: 80) == nil)
    }

    @MainActor
    @Test func loaderEntersFailedStateWhenDownloadFails() async throws {
        let fixture = try ImageCacheFixture()
        let store = CoverImageStore(cache: BinaryImageCache(directory: fixture.cacheDirectory)) { _ in
            throw URLError(.fileDoesNotExist)
        }
        let loader = ImageLoader(url: url, store: store)
        #expect(loader.failed == false)
        loader.load()
        for _ in 0..<200 where !loader.failed { try await Task.sleep(nanoseconds: 10_000_000) }
        #expect(loader.failed)
        #expect(loader.image == nil)
    }

    @MainActor
    @Test func loaderLoadsThumbnailWhenTargetGiven() async throws {
        let fixture = try ImageCacheFixture()
        let png = ImageCacheFixture.png(width: 400, height: 400)
        let store = CoverImageStore(cache: BinaryImageCache(directory: fixture.cacheDirectory)) { _ in png }
        let loader = ImageLoader(url: url, store: store, maxPixelSize: 100)
        loader.load()
        for _ in 0..<200 where loader.image == nil { try await Task.sleep(nanoseconds: 10_000_000) }
        let image = try #require(loader.image)
        #expect(max(image.size.width * image.scale, image.size.height * image.scale) <= 100)
        #expect(loader.failed == false)
    }
}
