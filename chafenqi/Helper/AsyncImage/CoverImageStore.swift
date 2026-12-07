//
//  CoverImageStore.swift
//  chafenqi
//

import ImageIO
import UIKit

struct CoverImageStore: Sendable {
    typealias Downloader = @Sendable (URL) async throws -> Data

    static let shared = CoverImageStore()

    /// Downsampled thumbnails kept in memory; the disk cache keeps only the original data.
    private final class ThumbnailMemory: @unchecked Sendable {
        let images: NSCache<NSString, UIImage> = {
            let cache = NSCache<NSString, UIImage>()
            cache.countLimit = 400
            return cache
        }()
    }

    private let cache: BinaryImageCache
    private let downloader: Downloader
    private let thumbnails = ThumbnailMemory()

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

    // MARK: Thumbnails

    private func thumbnailKey(_ url: URL, _ maxPixelSize: Int) -> NSString {
        "\(url.absoluteString)#\(maxPixelSize)" as NSString
    }

    func cachedThumbnail(for url: URL, maxPixelSize: Int) -> UIImage? {
        thumbnails.images.object(forKey: thumbnailKey(url, maxPixelSize))
    }

    /// Cover decoded at no more than `maxPixelSize` pixels on its longest side.
    func thumbnail(for url: URL, maxPixelSize: Int) async -> UIImage? {
        if let hit = cachedThumbnail(for: url, maxPixelSize: maxPixelSize) { return hit }
        let file = cache.fileURL(for: url, category: .covers)
        var data = try? Data(contentsOf: file)
        var full: UIImage?
        if data == nil {
            full = await image(for: url)
            guard full != nil else { return nil }
            data = try? Data(contentsOf: file)
        }
        guard !Task.isCancelled else { return nil }
        var result = data.flatMap { Self.downsample(data: $0, maxPixelSize: maxPixelSize) }
        if result == nil, let full {
            result = Self.redraw(full, maxPixelSize: maxPixelSize)
        }
        if let result {
            thumbnails.images.setObject(result, forKey: thumbnailKey(url, maxPixelSize))
        }
        return result
    }

    static func downsample(data: Data, maxPixelSize: Int) -> UIImage? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions) else { return nil }
        if let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
           let w = props[kCGImagePropertyPixelWidth] as? Int,
           let h = props[kCGImagePropertyPixelHeight] as? Int,
           max(w, h) <= maxPixelSize {
            // Already small enough: never upscale.
            return UIImage(data: data)
        }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ] as CFDictionary
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return nil }
        return UIImage(cgImage: cgImage)
    }

    private static func redraw(_ image: UIImage, maxPixelSize: Int) -> UIImage {
        let longest = max(image.size.width, image.size.height)
        guard longest > CGFloat(maxPixelSize) else { return image }
        let ratio = CGFloat(maxPixelSize) / longest
        let size = CGSize(width: image.size.width * ratio, height: image.size.height * ratio)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}
