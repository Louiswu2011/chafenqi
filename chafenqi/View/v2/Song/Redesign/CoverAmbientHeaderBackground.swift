//
//  CoverAmbientHeaderBackground.swift
//  chafenqi
//

import SwiftUI
import UIKit
import CoreImage

@MainActor
final class CoverArtworkLoader: ObservableObject {
    private struct CachedVisuals {
        let palette: CoverColorPalette
        let ambientImage: UIImage?
    }

    @Published private(set) var image: UIImage?
    @Published private(set) var palette: CoverColorPalette?
    @Published private(set) var ambientImage: UIImage?

    private static let cacheLock = NSLock()
    private static var visualCache: [URL: CachedVisuals] = [:]
    private static let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    private var currentURL: URL?

    func load(url: URL) async {
        if currentURL != url {
            currentURL = url
            image = CoverImageStore.shared.cachedImage(for: url)
            if let cached = Self.cachedVisuals(for: url) {
                palette = cached.palette
                ambientImage = cached.ambientImage
            } else {
                palette = nil
                ambientImage = nil
            }
        }

        if let existing = image ?? CoverImageStore.shared.cachedImage(for: url) {
            if image !== existing {
                image = existing
            }
            if palette == nil || ambientImage == nil {
                await extractVisualsIfNeeded(from: existing, for: url)
            }
            return
        }

        guard let fetched = await CoverImageStore.shared.image(for: url) else {
            return
        }
        guard !Task.isCancelled, currentURL == url else { return }
        image = fetched
        await extractVisualsIfNeeded(from: fetched, for: url)
    }

    private func extractVisualsIfNeeded(from image: UIImage, for url: URL) async {
        if let cached = Self.cachedVisuals(for: url) {
            palette = cached.palette
            ambientImage = cached.ambientImage
            return
        }
        let computed = await Task.detached(priority: .utility) { () -> CachedVisuals? in
            guard let palette = Self.computePalette(from: image) else { return nil }
            let ambient = Self.renderPreblurredAmbient(from: image)
            return CachedVisuals(palette: palette, ambientImage: ambient)
        }.value
        guard !Task.isCancelled, currentURL == url, let computed else { return }
        Self.storeVisuals(computed, for: url)
        palette = computed.palette
        ambientImage = computed.ambientImage
    }

    private static func cachedVisuals(for url: URL) -> CachedVisuals? {
        cacheLock.withLock { visualCache[url] }
    }

    private static func storeVisuals(_ visuals: CachedVisuals, for url: URL) {
        cacheLock.withLock {
            if visualCache.count > 100 {
                visualCache.removeAll()
            }
            visualCache[url] = visuals
        }
    }

    /// Pre-render a tiny 64x64 blurred & saturated ambient image off the main thread
    /// so animating the header height never re-runs live GPU Gaussian blur per frame (keeps 120fps).
    nonisolated private static func renderPreblurredAmbient(from image: UIImage) -> UIImage? {
        guard let cgImage = image.cgImage else { return nil }
        let targetSide: CGFloat = 64
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: targetSide, height: targetSide))
        let downsampled = renderer.image { _ in
            UIImage(cgImage: cgImage).draw(in: CGRect(x: 0, y: 0, width: targetSide, height: targetSide))
        }
        guard let smallCG = downsampled.cgImage else { return nil }

        let input = CIImage(cgImage: smallCG)
        let extent = input.extent

        var current = input
        if let colorFilter = CIFilter(name: "CIColorControls") {
            colorFilter.setValue(current, forKey: kCIInputImageKey)
            colorFilter.setValue(1.25, forKey: kCIInputSaturationKey)
            if let out = colorFilter.outputImage {
                current = out
            }
        }

        let clamped = current.clampedToExtent()
        if let blurFilter = CIFilter(name: "CIGaussianBlur") {
            blurFilter.setValue(clamped, forKey: kCIInputImageKey)
            blurFilter.setValue(9.5, forKey: kCIInputRadiusKey)
            if let blurred = blurFilter.outputImage?.cropped(to: extent),
               let outputCG = ciContext.createCGImage(blurred, from: extent) {
                return UIImage(cgImage: outputCG)
            }
        }
        return downsampled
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

    let ambientImage: UIImage?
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
        // Use Color.clear.overlay so scaledToFill NEVER widens parent ZStack past screen width.
        Color.clear
            .frame(height: height)
            .overlay {
                ZStack(alignment: .top) {
                    if let ambientImage {
                        Image(uiImage: ambientImage)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFill()
                            .opacity(colorScheme == .dark ? 0.72 : 0.68)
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

                    // Adaptive contrast scrim dissolving cleanly into systemGroupedBackground
                    LinearGradient(
                        stops: [
                            .init(
                                color: colorScheme == .dark
                                    ? Color.black.opacity(0.30)
                                    : Color.white.opacity(0.28),
                                location: 0.0
                            ),
                            .init(
                                color: colorScheme == .dark
                                    ? Color.black.opacity(0.08)
                                    : Color.white.opacity(0.06),
                                location: 0.36
                            ),
                            .init(color: Color(.systemGroupedBackground), location: 0.96)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
            }
            .clipped()
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .ignoresSafeArea(edges: .top)
            .allowsHitTesting(false)
    }
}

/// Flexible artwork view with NO hardcoded inner frame so matchedGeometryEffect
/// truly interpolates its size from 184x184 down to 64x64 at 120fps without cross-fading.
struct SongArtworkView: View {
    @Environment(\.colorScheme) private var colorScheme

    let image: UIImage?
    let cornerRadius: CGFloat
    let shadowColor: Color
    var isCompact: Bool = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        GeometryReader { proxy in
            ZStack {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                } else {
                    Rectangle()
                        .fill(Color(.tertiarySystemFill))
                        .overlay {
                            Image(systemName: "music.note")
                                .font(isCompact ? .title3 : .largeTitle)
                                .foregroundStyle(.secondary)
                        }
                }
            }
            .clipShape(shape)
        }
        .aspectRatio(1, contentMode: .fit)
        .overlay(
            shape.strokeBorder(
                colorScheme == .dark
                    ? Color.white.opacity(0.20)
                    : Color.black.opacity(0.08),
                lineWidth: 0.5
            )
        )
        .shadow(
            color: shadowColor.opacity(0.28),
            radius: isCompact ? 10 : 20,
            x: 0,
            y: isCompact ? 4 : 10
        )
    }
}
