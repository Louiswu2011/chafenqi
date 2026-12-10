import UIKit

enum ChuniChartExportRange: String, CaseIterable, Identifiable {
    case doodle, view, full

    var id: String { rawValue }

    var title: String {
        switch self {
        case .doodle: "涂鸦所在列"
        case .view: "当前画面"
        case .full: "整张谱面"
        }
    }
}

enum ChuniChartDismissDecision: Equatable {
    case dismiss, springBack
}

/// 查看器的纯数值规则。所有长度均以图片像素为内容坐标（zoom 1 时 1pt = 1px）。
enum ChuniChartViewerLogic {
    static let minZoomFactor: CGFloat = 0.4
    static let maxZoomFactor: CGFloat = 6
    static let doubleTapFactor: CGFloat = 2.5
    static let dismissDistance: CGFloat = 120
    static let dismissVelocity: CGFloat = 800

    static func fitZoomScale(imagePixelSize: CGSize, viewportSize: CGSize, topBarHeight: CGFloat, bottomBarHeight: CGFloat) -> CGFloat {
        guard imagePixelSize.height > 0 else { return 1 }
        let available = max(1, viewportSize.height - topBarHeight - bottomBarHeight)
        return available / imagePixelSize.height
    }

    static func zoomRange(fit: CGFloat) -> ClosedRange<CGFloat> {
        (fit * minZoomFactor)...(fit * maxZoomFactor)
    }

    static func doubleTapTargetScale(current: CGFloat, fit: CGFloat) -> CGFloat {
        current > fit * 1.05 ? fit : fit * doubleTapFactor
    }

    static func visibleFraction(contentOffsetX: CGFloat, zoomScale: CGFloat, viewportWidth: CGFloat, imagePixelWidth: CGFloat) -> ClosedRange<CGFloat> {
        let contentWidth = imagePixelWidth * zoomScale
        guard contentWidth > 0 else { return 0...1 }
        let lower = min(max(contentOffsetX / contentWidth, 0), 1)
        let upper = min(max((contentOffsetX + viewportWidth) / contentWidth, lower), 1)
        return lower...upper
    }

    static func thumbFrame(visible: ClosedRange<CGFloat>, trackWidth: CGFloat, minWidth: CGFloat = 14) -> (x: CGFloat, width: CGFloat) {
        let width = min(max((visible.upperBound - visible.lowerBound) * trackWidth, minWidth), trackWidth)
        let x = min(max(visible.lowerBound * trackWidth, 0), trackWidth - width)
        return (x, width)
    }

    static func contentOffsetX(forScrubFraction f: CGFloat, zoomScale: CGFloat, viewportWidth: CGFloat, imagePixelWidth: CGFloat) -> CGFloat {
        let contentWidth = imagePixelWidth * zoomScale
        let center = min(max(f, 0), 1) * contentWidth
        let maxOffset = max(0, contentWidth - viewportWidth)
        return min(max(center - viewportWidth / 2, 0), maxOffset)
    }

    static func doodleMarkers(strokeBounds: [CGRect], imagePixelWidth: CGFloat, trackWidth: CGFloat, minWidth: CGFloat = 3) -> [ClosedRange<CGFloat>] {
        guard imagePixelWidth > 0 else { return [] }
        return strokeBounds.map { rect in
            let lower = min(max(rect.minX / imagePixelWidth * trackWidth, 0), trackWidth)
            let upper = min(max(rect.maxX / imagePixelWidth * trackWidth, 0), trackWidth)
            let width = max(upper - lower, minWidth)
            let start = min(lower, max(trackWidth - width, 0))
            return start...(start + width)
        }
    }

    static func canBeginDismissPan(isDrawing: Bool, zoomScale: CGFloat, fit: CGFloat, translation: CGPoint) -> Bool {
        !isDrawing
            && zoomScale <= fit * 1.001
            && translation.y > 0
            && abs(translation.y) > abs(translation.x)
    }

    static func dismissDecision(translationY: CGFloat, velocityY: CGFloat) -> ChuniChartDismissDecision {
        translationY > dismissDistance || velocityY > dismissVelocity ? .dismiss : .springBack
    }

    static func defaultExportRange(hasDrawing: Bool) -> ChuniChartExportRange {
        hasDrawing ? .doodle : .view
    }

    static func availableExportRanges(hasDrawing: Bool) -> [ChuniChartExportRange] {
        hasDrawing ? [.doodle, .view, .full] : [.view, .full]
    }

    // 「涂鸦所在列」的取列和留白（对应原型 doodleRect）
    private static let minDoodleColumns = 3
    private static let doodleLeadingPad: CGFloat = 36
    private static let doodleTrailingPad: CGFloat = 12
    private static let fallbackTargetWidth: CGFloat = 480
    private static let fallbackMinPad: CGFloat = 80

    static func exportRect(range: ChuniChartExportRange, imagePixelSize: CGSize, visibleRect: CGRect, drawingBounds: CGRect?, columns: [ClosedRange<CGFloat>]) -> CGRect? {
        let imageRect = CGRect(origin: .zero, size: imagePixelSize)
        switch range {
        case .full:
            return imageRect
        case .view:
            let r = visibleRect.intersection(imageRect)
            return r.isNull || r.isEmpty ? nil : r
        case .doodle:
            guard let bounds = drawingBounds, !bounds.isNull, !bounds.isEmpty else { return nil }
            let width = imagePixelSize.width
            guard !columns.isEmpty else {
                let pad = max(fallbackMinPad, (fallbackTargetWidth - bounds.width) / 2)
                let x0 = max(0, bounds.minX - pad)
                let x1 = min(width, bounds.maxX + pad)
                return CGRect(x: x0, y: 0, width: x1 - x0, height: imagePixelSize.height)
            }
            var overlapped = columns.indices.filter { columns[$0].upperBound >= bounds.minX && columns[$0].lowerBound <= bounds.maxX }
            if overlapped.isEmpty {
                // 涂鸦完全落在间隙或图外：取离涂鸦中心最近的一列
                let mid = bounds.midX
                let nearest = columns.indices.min { abs(midpoint(columns[$0]) - mid) < abs(midpoint(columns[$1]) - mid) }!
                overlapped = [nearest]
            }
            var c0 = overlapped.first!
            var c1 = overlapped.last!
            while c1 - c0 + 1 < minDoodleColumns {
                if c0 > 0 { c0 -= 1 } else if c1 < columns.count - 1 { c1 += 1 } else { break }
            }
            let x0 = max(0, columns[c0].lowerBound - doodleLeadingPad)
            let x1 = min(width, columns[c1].upperBound + doodleTrailingPad)
            return CGRect(x: x0, y: 0, width: x1 - x0, height: imagePixelSize.height)
        }
    }

    private static func midpoint(_ r: ClosedRange<CGFloat>) -> CGFloat { (r.lowerBound + r.upperBound) / 2 }

    /// 旋转或栏高变化后还原画面：保持中心点和相对缩放。`newViewportSize` 是画布 bounds，
    /// `screenCenter` 是中心点要落在的屏幕位置（默认 bounds 中心；有上下栏时是两栏之间的中心）。
    /// 返回的 `contentOffset` 是 `UIScrollView.contentOffset` 的真实值，范围为
    /// `-inset.left ... contentWidth - bounds + inset.right`（纵向同理），所以谱面开头会落在左安全区边缘。
    /// 缩放结果与 `insets` 无关，调用方可先用默认值算缩放，设置后再带上真实 inset 算偏移。
    static func preservedViewport(oldCenterInImage: CGPoint, oldRelativeZoom: CGFloat, newFit: CGFloat, newViewportSize: CGSize, imagePixelSize: CGSize, insets: UIEdgeInsets = .zero, screenCenter: CGPoint? = nil) -> (zoom: CGFloat, contentOffset: CGPoint) {
        let range = zoomRange(fit: newFit)
        let zoom = min(max(newFit * oldRelativeZoom, range.lowerBound), range.upperBound)
        let target = screenCenter ?? CGPoint(x: newViewportSize.width / 2, y: newViewportSize.height / 2)
        func offset(center: CGFloat, content: CGFloat, viewport: CGFloat, screen: CGFloat, before: CGFloat, after: CGFloat) -> CGFloat {
            let lower = -before
            let upper = max(lower, content * zoom - viewport + after)
            return min(max(center * zoom - screen, lower), upper)
        }
        return (zoom, CGPoint(
            x: offset(center: oldCenterInImage.x, content: imagePixelSize.width, viewport: newViewportSize.width, screen: target.x, before: insets.left, after: insets.right),
            y: offset(center: oldCenterInImage.y, content: imagePixelSize.height, viewport: newViewportSize.height, screen: target.y, before: insets.top, after: insets.bottom)
        ))
    }
}
