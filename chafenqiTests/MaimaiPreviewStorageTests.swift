//
//  MaimaiPreviewStorageTests.swift
//  chafenqiTests
//

import XCTest
@testable import chafenqi

final class MaimaiPreviewStorageTests: XCTestCase {
    private var base: URL!
    private var root: URL { base.appendingPathComponent("caches", isDirectory: true) }
    private var support: URL { base.appendingPathComponent("support", isDirectory: true) }
    private let fm = FileManager.default

    override func setUpWithError() throws {
        base = fm.temporaryDirectory.appendingPathComponent("preview-storage-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: base, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? fm.removeItem(at: base)
    }

    private func write(_ bytes: Int, to url: URL) throws {
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(repeating: 7, count: bytes).write(to: url)
    }

    private func populate() throws {
        try write(10_000, to: root.appendingPathComponent("charts/1.txt"))
        try write(50_000, to: root.appendingPathComponent("audio/1.mp3"))
        try write(1_000, to: root.appendingPathComponent("audio/2.abc.part"))
        try write(2_000, to: root.appendingPathComponent("player/index.html"))
        try write(2_000, to: root.appendingPathComponent("player/skin/.skin-version"))
        try write(30_000, to: support.appendingPathComponent("skin/1.2.0/a.png"))
        try write(100, to: support.appendingPathComponent("skin/1.10.0/b.png"))
    }

    func testDirectorySizeOfMissingDirectoryIsZero() {
        XCTAssertEqual(MaimaiPreviewResourceStore.directorySize(at: base.appendingPathComponent("nope")), 0)
    }

    func testChartCacheSizeCountsChartsAndAudioOnly() throws {
        try populate()
        let size = MaimaiPreviewResourceStore.chartCacheSize(rootDirectory: root)
        XCTAssertGreaterThanOrEqual(size, 61_000)
        let player = MaimaiPreviewResourceStore.directorySize(at: root.appendingPathComponent("player"))
        let whole = MaimaiPreviewResourceStore.directorySize(at: root)
        XCTAssertGreaterThan(player, 0)
        XCTAssertLessThan(size, whole)
    }

    func testClearChartCacheKeepsPlayerStagingAndSkin() throws {
        try populate()
        try MaimaiPreviewResourceStore.clearChartCache(rootDirectory: root)
        XCTAssertEqual(MaimaiPreviewResourceStore.chartCacheSize(rootDirectory: root), 0)
        XCTAssertFalse(fm.fileExists(atPath: root.appendingPathComponent("charts/1.txt").path))
        XCTAssertFalse(fm.fileExists(atPath: root.appendingPathComponent("audio/1.mp3").path))
        XCTAssertTrue(fm.fileExists(atPath: root.appendingPathComponent("player/index.html").path))
        XCTAssertTrue(fm.fileExists(atPath: root.appendingPathComponent("player/skin/.skin-version").path))
        XCTAssertTrue(fm.fileExists(atPath: support.appendingPathComponent("skin/1.2.0/a.png").path))
    }

    func testClearChartCacheOnMissingRootDoesNotThrow() throws {
        XCTAssertNoThrow(try MaimaiPreviewResourceStore.clearChartCache(rootDirectory: root))
    }

    func testInstalledSkinVersionPicksNumericallyLatest() throws {
        XCTAssertNil(MaimaiPreviewResourceStore.installedSkinVersion(supportDirectory: support))
        try populate()
        XCTAssertEqual(MaimaiPreviewResourceStore.installedSkinVersion(supportDirectory: support), "1.10.0")
    }

    func testInstalledSkinVersionIgnoresTempDirectories() throws {
        try write(10, to: support.appendingPathComponent("skin/.tmp-ABC/x"))
        XCTAssertNil(MaimaiPreviewResourceStore.installedSkinVersion(supportDirectory: support))
    }

    func testInstalledSkinSizeCoversSkinDirectory() throws {
        try populate()
        XCTAssertGreaterThanOrEqual(MaimaiPreviewResourceStore.installedSkinSize(supportDirectory: support), 30_100)
    }

    func testDeleteSkinRemovesInstalledAndStagedCopyButNotCache() throws {
        try populate()
        try MaimaiPreviewResourceStore.deleteSkin(supportDirectory: support, rootDirectory: root)
        XCTAssertNil(MaimaiPreviewResourceStore.installedSkinVersion(supportDirectory: support))
        XCTAssertFalse(fm.fileExists(atPath: root.appendingPathComponent("player/skin").path))
        XCTAssertTrue(fm.fileExists(atPath: root.appendingPathComponent("player/index.html").path))
        XCTAssertTrue(fm.fileExists(atPath: root.appendingPathComponent("charts/1.txt").path))
    }
}
