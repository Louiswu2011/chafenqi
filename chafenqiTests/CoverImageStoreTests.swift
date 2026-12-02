//
//  CoverImageStoreTests.swift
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

private struct StubError: Error {}

final class CoverImageStoreTests: XCTestCase {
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

    private func rowCount(_ c: NSPersistentContainer) throws -> Int {
        try c.viewContext.count(for: NSFetchRequest<NSManagedObject>(entityName: "CoverCache"))
    }

    private static let png: Data = {
        UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1)).pngData { ctx in
            UIColor.red.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
        }
    }()

    private let url = URL(string: "https://example.com/cover/1.png")!

    func testConcurrentRequestsDownloadOnce() async throws {
        let container = makeContainer()
        let counter = Counter()
        let store = CoverImageStore(container: container, downloader: { _ in
            counter.inc()
            try await Task.sleep(nanoseconds: 100_000_000)
            return Self.png
        })
        let u = url
        let results = await withTaskGroup(of: UIImage?.self) { group -> [UIImage?] in
            for _ in 0..<5 { group.addTask { await store.image(for: u) } }
            var r: [UIImage?] = []
            for await x in group { r.append(x) }
            return r
        }
        XCTAssertEqual(results.compactMap { $0 }.count, 5)
        XCTAssertEqual(counter.value, 1)
        XCTAssertEqual(try rowCount(container), 1)
    }

    func testNewStoreReadsFromDisk() async throws {
        let container = makeContainer()
        let counter = Counter()
        let dl: CoverImageStore.Downloader = { _ in counter.inc(); return Self.png }
        let first = CoverImageStore(container: container, downloader: dl)
        let a = await first.image(for: url)
        XCTAssertNotNil(a)
        XCTAssertEqual(counter.value, 1)

        let second = CoverImageStore(container: container, downloader: dl)
        XCTAssertNil(second.cachedImage(for: url))
        let b = await second.image(for: url)
        XCTAssertNotNil(b)
        XCTAssertEqual(counter.value, 1)
        XCTAssertEqual(try rowCount(container), 1)
    }

    func testSecondRequestHitsMemory() async throws {
        let container = makeContainer()
        let counter = Counter()
        let store = CoverImageStore(container: container, downloader: { _ in counter.inc(); return Self.png })
        _ = await store.image(for: url)
        XCTAssertNotNil(store.cachedImage(for: url))
        _ = await store.image(for: url)
        XCTAssertEqual(counter.value, 1)
    }

    func testDownloadFailureReturnsNilAndRetries() async throws {
        let container = makeContainer()
        let counter = Counter()
        let fail = Counter()
        let store = CoverImageStore(container: container, downloader: { _ in
            counter.inc()
            if fail.value == 0 { throw StubError() }
            return Self.png
        })
        let a = await store.image(for: url)
        XCTAssertNil(a)
        XCTAssertEqual(try rowCount(container), 0)
        fail.inc()
        let b = await store.image(for: url)
        XCTAssertNotNil(b)
        XCTAssertEqual(counter.value, 2)
        XCTAssertEqual(try rowCount(container), 1)
    }

    func testUndecodableDataIsNotStored() async throws {
        let container = makeContainer()
        let store = CoverImageStore(container: container, downloader: { _ in Data([1, 2, 3]) })
        let a = await store.image(for: url)
        XCTAssertNil(a)
        XCTAssertEqual(try rowCount(container), 0)
    }
}
