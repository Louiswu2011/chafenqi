//
//  CacheController.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/5/8.
//

import Foundation
import CoreData

struct CacheController: Sendable {
    static let shared = CacheController()

    private let cache: BinaryImageCache
    private let legacyDirectory: URL

    init(cache: BinaryImageCache = .shared, legacyDirectory: URL = NSPersistentContainer.defaultDirectoryURL()) {
        self.cache = cache
        self.legacyDirectory = legacyDirectory
    }

    func getCacheSize() async -> String {
        let byteSize = await cache.byteCount()
        guard byteSize != 0 else { return "0 KB" }
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: byteSize)
    }

    func clearCache() async {
        do {
            try await cache.clear()
        } catch {
            print("[CacheController] Failed to purge cache: \(error.localizedDescription)")
        }
    }

    func removeLegacyCache() async {
        await cache.removeLegacyCache(in: legacyDirectory)
    }
}
