import UIKit
import PencilKit

enum ChuniChartExportRenderer {
    /// 黑底 → 谱面 → 涂鸦（深色 trait 下渲染）。输出像素尺寸 = `rect.size × scale`，`format.scale = 1`。
    /// `rect` 是图片像素坐标；`image.scale != 1` 时按像素尺寸（`size × scale`）取坐标。
    static func render(image: UIImage, drawing: PKDrawing, rect: CGRect, scale: CGFloat = 1) -> UIImage {
        let outputSize = CGSize(width: max(1, (rect.width * scale).rounded()), height: max(1, (rect.height * scale).rounded()))
        let pixelSize = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        // PKDrawing.image 按当前 trait 渲染：黑/白笔在浅色外观下会反色。查看器固定深色，导出必须与屏幕一致。
        // PencilKit 对空画或 scale < 1 的渲染会崩溃，所以空画跳过、最小按 1 渲染再缩放。
        var ink: UIImage?
        if !drawing.strokes.isEmpty {
            UITraitCollection(userInterfaceStyle: .dark).performAsCurrent {
                ink = drawing.image(from: rect, scale: max(1, scale))
            }
        }
        return UIGraphicsImageRenderer(size: outputSize, format: format).image { ctx in
            UIColor.black.setFill()
            ctx.fill(CGRect(origin: .zero, size: outputSize))
            ctx.cgContext.saveGState()
            ctx.cgContext.scaleBy(x: outputSize.width / rect.width, y: outputSize.height / rect.height)
            image.draw(in: CGRect(origin: CGPoint(x: -rect.minX, y: -rect.minY), size: pixelSize))
            ctx.cgContext.restoreGState()
            ink?.draw(in: CGRect(origin: .zero, size: outputSize))
        }
    }
}
