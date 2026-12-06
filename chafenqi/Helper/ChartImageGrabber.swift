//
//  ChartImageGrabber.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/1/22.
//

import Foundation
import UIKit

struct ChartImageGrabber {
    typealias Downloader = @Sendable (URL) async throws -> Data

    private let cache: BinaryImageCache
    private let downloader: Downloader

    init(cache: BinaryImageCache = .shared, downloader: Downloader? = nil) {
        self.cache = cache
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
        do {
            return try await cache.image(for: chartURL, category: .charts) {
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

                return BinaryImageCache.Download(image: merged, data: merged.pngData())
            }
        } catch {
            throw CFQError.requestTimeoutError
        }
    }

    private func downloadImage(url: URL) async throws -> UIImage {
        let data = try await downloader(url)
        guard let image = UIImage(data: data) else { throw CFQError.BadRequestError }
        return image
    }
}
