//
//  CoverAmbientHeaderBackground.swift
//  chafenqi
//

import SwiftUI
import UIKit

@MainActor
final class CoverArtworkLoader: ObservableObject {
    @Published private(set) var image: UIImage?
    @Published private(set) var palette: CoverColorPalette?

    private static let paletteLock = NSLock()
    private static var paletteCache: [URL: CoverColorPalette] = [:]

    private var currentURL: URL?

    func load(url: URL) async {
        if currentURL != url {
            currentURL = url
            image = CoverImageStore.shared.cachedImage(for: url)
            palette = Self.cachedPalette(for: url)
        }

        if let existing = image ?? CoverImageStore.shared.cachedImage(for: url) {
            if image !== existing {
                image = existing
            }
            if palette == nil {
                await extractPaletteIfNeeded(from: existing, for: url)
            }
            return
        }

        guard let fetched = await CoverImageStore.shared.image(for: url) else {
            return
        }
        guard !Task.isCancelled, currentURL == url else { return }
        image = fetched
        await extractPaletteIfNeeded(from: fetched, for: url)
    }

    private func extractPaletteIfNeeded(from image: UIImage, for url: URL) async {
        if let cached = Self.cachedPalette(for: url) {
            palette = cached
            return
        }
        let computed = await Task.detached(priority: .utility) {
            Self.computePalette(from: image)
        }.value
        guard !Task.isCancelled, currentURL == url, let computed else { return }
        Self.storePalette(computed, for: url)
        palette = computed
    }

    private static func cachedPalette(for url: URL) -> CoverColorPalette? {
        paletteLock.withLock { paletteCache[url] }
    }

    private static func storePalette(_ palette: CoverColorPalette, for url: URL) {
        paletteLock.withLock {
            if paletteCache.count > 200 {
                paletteCache.removeAll()
            }
            paletteCache[url] = palette
        }
    }

    nonisolated private static func computePalette(from image: UIImage) -> CoverColorPalette? {
        guard let cgImage = image.cgImage else { return nil }
        let width = 16
        let height = 16
        let bytesPerPixel = 4
        let bytesPerRow = width * bytesPerPixel
        var rawBytes = [UInt8](repeating: 0, count: width * height * bytesPerPixel)

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        guard let context = CGContext(
            data: &rawBytes,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            return nil
        }

        context.interpolationQuality = .low
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        var weightedR = 0.0
        var weightedG = 0.0
        var weightedB = 0.0
        var totalWeight = 0.0

        for index in stride(from: 0, to: rawBytes.count, by: bytesPerPixel) {
            let alpha = Double(rawBytes[index + 3]) / 255.0
            guard alpha > 0.05 else { continue }
            let r = min(Double(rawBytes[index]) / (255.0 * alpha), 1.0)
            let g = min(Double(rawBytes[index + 1]) / (255.0 * alpha), 1.0)
            let b = min(Double(rawBytes[index + 2]) / (255.0 * alpha), 1.0)
            let saturation = SongRGBColor(r: r, g: g, b: b).hsb.saturation
            let weight = (0.35 + saturation * 1.4) * alpha
            weightedR += r * weight
            weightedG += g * weight
            weightedB += b * weight
            totalWeight += weight
        }

        guard totalWeight > 0 else {
            return CoverColorPalette(source: SongRGBColor(r: 0.5, g: 0.5, b: 0.5))
        }

        let avg = SongRGBColor(
            r: weightedR / totalWeight,
            g: weightedG / totalWeight,
            b: weightedB / totalWeight
        )
        return CoverColorPalette(source: avg)
    }
}

struct CoverAmbientHeaderBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    let image: UIImage?
    let palette: CoverColorPalette?
    let theme: SongGameTheme
    let height: CGFloat

    private var ambientTint: Color {
        if let palette {
            return palette.ambientColor(for: colorScheme)
        }
        return theme.primaryColor(for: colorScheme)
    }

    var body: some View {
        ZStack(alignment: .top) {
            // Layer 1: Enlarged blurred saturated artwork + fallback ambient tint
            Group {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(height: height + 80)
                        .frame(maxWidth: .infinity)
                        .clipped()
                        .blur(radius: 48)
                        .saturation(1.22)
                        .opacity(colorScheme == .dark ? 0.72 : 0.66)
                } else {
                    LinearGradient(
                        colors: [
                            ambientTint.opacity(colorScheme == .dark ? 0.45 : 0.35),
                            ambientTint.opacity(0.08)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
            }
            .frame(height: height)
            .clipped()
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .white, location: 0.0),
                        .init(color: .white.opacity(0.65), location: 0.45),
                        .init(color: .white.opacity(0.20), location: 0.78),
                        .init(color: .clear, location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

            // Layer 2: Adaptive contrast scrim dissolving into systemGroupedBackground
            LinearGradient(
                stops: [
                    .init(
                        color: colorScheme == .dark
                            ? Color.black.opacity(0.32)
                            : Color.white.opacity(0.28),
                        location: 0.0
                    ),
                    .init(
                        color: colorScheme == .dark
                            ? Color.black.opacity(0.08)
                            : Color.white.opacity(0.06),
                        location: 0.38
                    ),
                    .init(color: Color(.systemGroupedBackground), location: 0.96)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: height)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .ignoresSafeArea(edges: .top)
        .allowsHitTesting(false)
    }
}

struct SongArtworkView: View {
    @Environment(\.colorScheme) private var colorScheme

    let image: UIImage?
    let size: CGFloat
    let cornerRadius: CGFloat
    let shadowColor: Color

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Rectangle()
                    .fill(Color(.tertiarySystemFill))
                    .overlay {
                        Image(systemName: "music.note")
                            .font(size > 100 ? .largeTitle : .title3)
                            .foregroundStyle(.secondary)
                    }
            }
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .overlay(
            shape.strokeBorder(
                colorScheme == .dark
                    ? Color.white.opacity(0.20)
                    : Color.black.opacity(0.08),
                lineWidth: 0.5
            )
        )
        .shadow(
            color: shadowColor.opacity(0.30),
            radius: size > 100 ? 22 : 10,
            x: 0,
            y: size > 100 ? 10 : 4
        )
    }
}
