//
//  ChartImageGrabber.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/1/22.
//

import Foundation
import SwiftUI
import CoreData
import UIKit

struct ChartImageGrabber {
    typealias Downloader = @Sendable (URL) async throws -> Data

    private static let entityName = "ChartCache"

    private let injectedContainer: NSPersistentContainer?
    private let downloader: Downloader

    /// `container` defaults to `CacheController.shared.container` (resolved lazily).
    init(container: NSPersistentContainer? = nil, downloader: Downloader? = nil) {
        self.injectedContainer = container
        self.downloader = downloader ?? { url in try await URLSession.shared.data(for: URLRequest(url: url)).0 }
    }

    func getUrls(musicId: String, diffIndex: Int) -> [String] {
        return [
            "\(CFQServer.serverAddress)api/resource/chunithm/chart/image?musicId=\(musicId)&diff=\(diffIndex)&type=bar",
            "\(CFQServer.serverAddress)api/resource/chunithm/chart/image?musicId=\(musicId)&diff=\(diffIndex)&type=bg",
            "\(CFQServer.serverAddress)api/resource/chunithm/chart/image?musicId=\(musicId)&diff=\(diffIndex)&type=chart"
        ]
    }

    func downloadChartImage(musicId: String, diffIndex: Int) async throws -> UIImage {
        let urls = getUrls(musicId: musicId, diffIndex: diffIndex)
        guard let barURL = URL(string: urls[0]),
              let bgURL = URL(string: urls[1]),
              let chartURL = URL(string: urls[2]) else {
            throw CFQError.BadRequestError
        }
        let container = injectedContainer ?? CacheController.shared.container
        let key = chartURL.absoluteString

        if let image = await Self.readCache(container: container, key: key) {
            print("[ChartImageGrabber] Read from cache.")
            return image
        }

        do {
            async let barData = downloadImage(url: barURL)
            async let bgData = downloadImage(url: bgURL)
            async let chartData = downloadImage(url: chartURL)
            let images = try await [barData, bgData, chartData]

            let size = images[0].size
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            let rect = CGRect(origin: .zero, size: size)
            let merged = UIGraphicsImageRenderer(size: size, format: format).image { _ in
                images[0].draw(in: rect)
                images[1].draw(in: rect, blendMode: .normal, alpha: 1.0)
                images[2].draw(in: rect, blendMode: .normal, alpha: 1.0)
            }

            if let png = merged.pngData() {
                await Self.writeCache(container: container, key: key, data: png)
            }
            return merged
        } catch {
            throw CFQError.requestTimeoutError
        }
    }

    private func downloadImage(url: URL) async throws -> UIImage {
        let data = try await downloader(url)
        guard let image = UIImage(data: data) else { throw CFQError.BadRequestError }
        return image
    }

    /// Returns the cached image; a row whose data cannot be decoded is deleted and treated as a miss.
    private static func readCache(container: NSPersistentContainer, key: String) async -> UIImage? {
        let context = container.newBackgroundContext()
        return await context.perform {
            let request = NSFetchRequest<NSManagedObject>(entityName: entityName)
            request.predicate = NSPredicate(format: "imageUrl == %@", key)
            guard let rows = try? context.fetch(request), !rows.isEmpty else { return nil }
            for row in rows {
                if let data = row.value(forKey: "image") as? Data, let image = UIImage(data: data) {
                    return image
                }
            }
            rows.forEach { context.delete($0) }
            do { try context.save() } catch {
                print("[ChartImageGrabber] Failed to delete bad cache: \(error.localizedDescription)")
            }
            return nil
        }
    }

    private static func writeCache(container: NSPersistentContainer, key: String, data: Data) async {
        let context = container.newBackgroundContext()
        await context.perform {
            let request = NSFetchRequest<NSManagedObject>(entityName: entityName)
            request.predicate = NSPredicate(format: "imageUrl == %@", key)
            let existing = (try? context.fetch(request)) ?? []
            let row = existing.first ?? NSEntityDescription.insertNewObject(forEntityName: entityName, into: context)
            row.setValue(key, forKey: "imageUrl")
            row.setValue(data, forKey: "image")
            do {
                try context.save()
                print("[ChartImageGrabber] Saved \(key) to cache.")
            } catch {
                print("[ChartImageGrabber] Failed to save cache: \(error.localizedDescription)")
            }
        }
    }
}
