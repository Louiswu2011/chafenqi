import CoreGraphics

/// 从合成后的中二谱面图里找出每一列的 x 范围（像素坐标），用于导出「涂鸦所在列」。
/// 只做 CPU 计算，不要在主线程调用。
enum ChuniChartColumnDetector {
    // 阈值依据：对一张线上 Master 谱面（6850×1968，34 列）三层叠合后实测。
    // 列距 200px、间隙 50px；间隙是完全透明的（平均 alpha 约 0），而列内部底色很暗，
    // 平均亮度可以低到约 5，比间隙亮度（最高约 10）还低，所以带透明度的图只能按 alpha 判断。
    // 列内部的暗带（音符间空隙、车道缝）亮度低于 8 的最长连续 30px，间隙为 50px。
    // alpha 阈值在 8~30 之间都稳定得到 35 条间隙（34 列），取 12。
    private static let alphaGapThreshold: Double = 12
    // 全不透明的图（没有透明间隙）按预乘亮度判断，阈值取实测暗带上限。
    private static let luminanceGapThreshold: Double = 8
    // 间隙宽度下限：大于列内暗带（30px），小于真实间隙（50px）。
    private static let minGapWidth = 30
    private static let maxAnalysisHeight = 200

    static func columns(in image: CGImage) -> [ClosedRange<CGFloat>] {
        let w = image.width
        guard w > 0, image.height > 0 else { return [] }
        let h = min(image.height, maxAnalysisHeight)
        let bytesPerRow = w * 4
        var buffer = [UInt8](repeating: 0, count: bytesPerRow * h)
        let drawn = buffer.withUnsafeMutableBytes { raw -> Bool in
            guard let ctx = CGContext(
                data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: bytesPerRow,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            ctx.interpolationQuality = .medium
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard drawn else { return [] }

        var alpha = [Double](repeating: 0, count: w)
        var luminance = [Double](repeating: 0, count: w)
        for y in 0..<h {
            let row = y * bytesPerRow
            for x in 0..<w {
                let o = row + x * 4
                luminance[x] += 0.299 * Double(buffer[o]) + 0.587 * Double(buffer[o + 1]) + 0.114 * Double(buffer[o + 2])
                alpha[x] += Double(buffer[o + 3])
            }
        }
        let rows = Double(h)
        for x in 0..<w { alpha[x] /= rows; luminance[x] /= rows }

        let hasTransparency = (alpha.min() ?? 255) < 128
        let profile = hasTransparency ? alpha : luminance
        let threshold = hasTransparency ? alphaGapThreshold : luminanceGapThreshold

        var result: [ClosedRange<CGFloat>] = []
        var columnStart: Int?
        var darkRun = 0
        for x in 0...w {
            let dark = x == w || profile[x] < threshold
            if dark {
                darkRun += 1
                if darkRun == minGapWidth, let start = columnStart {
                    // 间隙成立：列在间隙起点之前结束
                    let end = x - minGapWidth + 1
                    if end - start >= minGapWidth { result.append(CGFloat(start)...CGFloat(end)) }
                    columnStart = nil
                }
            } else {
                if columnStart == nil { columnStart = x }
                darkRun = 0
            }
        }
        // 末尾的列：在 x == w 时 darkRun 只算一次，若没触发间隙，补上
        if let start = columnStart {
            var end = w
            while end > start && profile[end - 1] < threshold { end -= 1 }
            if end - start >= minGapWidth { result.append(CGFloat(start)...CGFloat(end)) }
        }
        return result.count >= 2 ? result : []
    }
}
