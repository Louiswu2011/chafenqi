//
//  CoverImageStore.swift
//  chafenqi
//

import UIKit

struct CoverImageStore: Sendable {
    typealias Downloader = @Sendable (URL) async throws -> Data

    static let shared = CoverImageStore()

    private let cache: BinaryImageCache
    private let downloader: Downloader

    init(cache: BinaryImageCache = .shared, downloader: Downloader? = nil) {
        self.cache = cache
        self.downloader = downloader ?? { url in try await URLSession.shared.data(from: url).0 }
    }

    func cachedImage(for url: URL) -> UIImage? {
        cache.cachedCover(for: url)
    }

    func storedImage(for url: URL) async -> UIImage? {
        await cache.storedImage(for: url, category: .covers)
    }

    func image(for url: URL) async -> UIImage? {
        try? await cache.image(for: url, category: .covers) {
            let data = try await downloader(url)
            guard let image = UIImage(data: data) else { throw CFQError.BadRequestError }
            return BinaryImageCache.Download(image: image, data: data)
        }
    }
}
