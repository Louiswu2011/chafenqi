import Testing
import UIKit
@testable import chafenqi

struct ChartImageGrabberTests {
    private func chartURL(_ grabber: ChartImageGrabber) throws -> URL {
        try #require(URL(string: grabber.getUrls(musicId: "1", diffIndex: 2)[2]))
    }

    @Test func cacheHitSkipsDownload() async throws {
        let fixture = try ImageCacheFixture()
        let cache = BinaryImageCache(directory: fixture.cacheDirectory)
        let grabber = ChartImageGrabber(cache: cache) { _ in throw URLError(.notConnectedToInternet) }
        try fixture.seed(ImageCacheFixture.png(width: 7, height: 3), at: cache.fileURL(for: try chartURL(grabber), category: .charts))

        let image = try await grabber.downloadChartImage(musicId: "1", diffIndex: 2)
        #expect(image.size == CGSize(width: 7, height: 3))
    }

    @Test func corruptCacheRedownloadsAndOverwrites() async throws {
        let fixture = try ImageCacheFixture()
        let cache = BinaryImageCache(directory: fixture.cacheDirectory)
        let counter = ImageDownloadCounter()
        let png = ImageCacheFixture.png()
        let grabber = ChartImageGrabber(cache: cache) { _ in
            _ = await counter.record()
            return png
        }
        let file = cache.fileURL(for: try chartURL(grabber), category: .charts)
        try fixture.seed(Data([1, 2, 3]), at: file)

        let image = try await grabber.downloadChartImage(musicId: "1", diffIndex: 2)
        #expect(await counter.count == 3)
        #expect(image.size == CGSize(width: 4, height: 2))
        #expect(UIImage(data: try Data(contentsOf: file))?.size == image.size)
    }

    @Test func concurrentRequestsMergeAndPersistAtFirstImageSize() async throws {
        let fixture = try ImageCacheFixture()
        let cache = BinaryImageCache(directory: fixture.cacheDirectory)
        let counter = ImageDownloadCounter()
        let bar = ImageCacheFixture.png()
        let other = ImageCacheFixture.png(width: 7, height: 3)
        let grabber = ChartImageGrabber(cache: cache) { url in
            _ = await counter.record()
            try await Task.sleep(nanoseconds: 100_000_000)
            return url.query?.hasSuffix("type=bar") == true ? bar : other
        }

        let sizes = try await withThrowingTaskGroup(of: CGSize.self) { group in
            for _ in 0..<5 {
                group.addTask {
                    let image = try await grabber.downloadChartImage(musicId: "1", diffIndex: 2)
                    #expect(image.scale == 1)
                    return image.size
                }
            }
            var sizes: [CGSize] = []
            for try await size in group { sizes.append(size) }
            return sizes
        }
        #expect(sizes == Array(repeating: CGSize(width: 4, height: 2), count: 5))
        #expect(await counter.count == 3)
        let file = cache.fileURL(for: try chartURL(grabber), category: .charts)
        #expect(UIImage(data: try Data(contentsOf: file))?.size == sizes.first)
    }

    @Test(.timeLimit(.minutes(1)))
    func chartDownloadStartedBeforeClearCannotRepopulate() async throws {
        let fixture = try ImageCacheFixture()
        let cache = BinaryImageCache(directory: fixture.cacheDirectory)
        let gate = ImageDownloadGate()
        let png = ImageCacheFixture.png()
        let grabber = ChartImageGrabber(cache: cache) { url in
            if url.query?.hasSuffix("type=chart") == true { await gate.pause() }
            return png
        }

        let task = Task { try await grabber.downloadChartImage(musicId: "1", diffIndex: 2) }
        await gate.waitUntilPaused()
        await CacheController(cache: cache, legacyDirectory: fixture.directory).clearCache()
        await gate.resume()

        #expect(try await task.value.size == CGSize(width: 4, height: 2))
        #expect(await cache.byteCount() == 0)
    }
}
