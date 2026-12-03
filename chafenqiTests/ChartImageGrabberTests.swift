//
//  ChartImageGrabberTests.swift
//  chafenqiTests
//

import XCTest
import CoreData
@testable import chafenqi

private final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var n = 0
    var value: Int { lock.lock(); defer { lock.unlock() }; return n }
    func inc() { lock.lock(); n += 1; lock.unlock() }
}

final class ChartImageGrabberTests: XCTestCase {
    private static let model: NSManagedObjectModel = {
        let url = Bundle(for: CacheController.self).url(forResource: "ImageCache", withExtension: "momd")!
        return NSManagedObjectModel(contentsOf: url)!
    }()

    private func makeContainer() -> NSPersistentContainer {
        let c = NSPersistentContainer(name: "ImageCache", managedObjectModel: Self.model)
        let d = NSPersistentStoreDescription()
        d.type = NSInMemoryStoreType
        c.persistentStoreDescriptions = [d]
        c.loadPersistentStores { _, error in XCTAssertNil(error) }
        return c
    }

    private static func png(width: Int = 4, height: Int = 2) -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).pngData { ctx in
            UIColor.red.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    private func chartUrl(_ grabber: ChartImageGrabber) -> String {
        grabber.getUrls(musicId: "1", diffIndex: 2)[2]
    }

    private func insertRow(_ c: NSPersistentContainer, url: String, data: Data) throws {
        let ctx = c.newBackgroundContext()
        try ctx.performAndWait {
            let row = NSEntityDescription.insertNewObject(forEntityName: "ChartCache", into: ctx)
            row.setValue(url, forKey: "imageUrl")
            row.setValue(data, forKey: "image")
            try ctx.save()
        }
    }

    private func rows(_ c: NSPersistentContainer) throws -> [Data] {
        let ctx = c.newBackgroundContext()
        return try ctx.performAndWait {
            try ctx.fetch(NSFetchRequest<NSManagedObject>(entityName: "ChartCache")).compactMap { $0.value(forKey: "image") as? Data }
        }
    }

    func testCacheHitSkipsDownload() async throws {
        let container = makeContainer()
        let counter = Counter()
        let grabber = ChartImageGrabber(container: container, downloader: { _ in counter.inc(); return Self.png() })
        try insertRow(container, url: chartUrl(grabber), data: Self.png(width: 7, height: 3))

        let image = try await grabber.downloadChartImage(musicId: "1", diffIndex: 2)
        XCTAssertEqual(counter.value, 0)
        XCTAssertEqual(image.size, CGSize(width: 7, height: 3))
    }

    func testCorruptCacheRedownloadsAndOverwrites() async throws {
        let container = makeContainer()
        let counter = Counter()
        let grabber = ChartImageGrabber(container: container, downloader: { _ in counter.inc(); return Self.png() })
        try insertRow(container, url: chartUrl(grabber), data: Data([1, 2, 3]))

        let image = try await grabber.downloadChartImage(musicId: "1", diffIndex: 2)
        XCTAssertEqual(counter.value, 3)
        XCTAssertEqual(image.size, CGSize(width: 4, height: 2))
        let stored = try rows(container)
        XCTAssertEqual(stored.count, 1)
        XCTAssertNotNil(UIImage(data: stored[0]))
    }

    func testDownloadWritesCacheWithFirstImageSize() async throws {
        let container = makeContainer()
        let counter = Counter()
        let grabber = ChartImageGrabber(container: container, downloader: { _ in counter.inc(); return Self.png() })

        let image = try await grabber.downloadChartImage(musicId: "1", diffIndex: 2)
        XCTAssertEqual(counter.value, 3)
        XCTAssertEqual(image.size, CGSize(width: 4, height: 2))
        XCTAssertEqual(image.scale, 1)
        let stored = try rows(container)
        XCTAssertEqual(stored.count, 1)
        XCTAssertEqual(UIImage(data: stored[0])?.size, CGSize(width: 4, height: 2))
    }
}
