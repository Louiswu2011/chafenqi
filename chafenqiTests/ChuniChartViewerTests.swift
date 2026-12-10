import XCTest
import UIKit
@testable import chafenqi

final class ChuniChartViewerLogicTests: XCTestCase {
    private typealias L = ChuniChartViewerLogic
    private let image = CGSize(width: 5050, height: 1584)

    func testFitZoomUsesAvailableHeight() {
        let fit = L.fitZoomScale(imagePixelSize: image, viewportSize: CGSize(width: 393, height: 852), topBarHeight: 98, bottomBarHeight: 96)
        XCTAssertEqual(fit, (852 - 98 - 96) / 1584, accuracy: 0.0001)
    }

    func testZoomRangeAndDoubleTap() {
        let range = L.zoomRange(fit: 0.4)
        XCTAssertEqual(range.lowerBound, 0.16, accuracy: 0.0001)
        XCTAssertEqual(range.upperBound, 2.4, accuracy: 0.0001)
        XCTAssertEqual(L.doubleTapTargetScale(current: 0.4, fit: 0.4), 1.0, accuracy: 0.0001)
        XCTAssertEqual(L.doubleTapTargetScale(current: 0.43, fit: 0.4), 0.4, accuracy: 0.0001)
    }

    func testThumbMinWidthAndClamp() {
        let frame = L.thumbFrame(visible: 0.99...1.0, trackWidth: 300)
        XCTAssertEqual(frame.width, 14, accuracy: 0.0001)
        XCTAssertEqual(frame.x, 286, accuracy: 0.0001)
    }

    func testVisibleFractionFromOffset() {
        let r = L.visibleFraction(contentOffsetX: 0, zoomScale: 0.2, viewportWidth: 200, imagePixelWidth: 5000)
        XCTAssertEqual(r.lowerBound, 0, accuracy: 0.0001)
        XCTAssertEqual(r.upperBound, 0.2, accuracy: 0.0001)
        let end = L.visibleFraction(contentOffsetX: 5000, zoomScale: 0.2, viewportWidth: 200, imagePixelWidth: 5000)
        XCTAssertEqual(end.upperBound, 1, accuracy: 0.0001)
    }

    func testScrubFractionCentersAndClamps() {
        XCTAssertEqual(L.contentOffsetX(forScrubFraction: 0, zoomScale: 0.5, viewportWidth: 393, imagePixelWidth: 5050), 0, accuracy: 0.0001)
        XCTAssertEqual(L.contentOffsetX(forScrubFraction: 1, zoomScale: 0.5, viewportWidth: 393, imagePixelWidth: 5050), 5050 * 0.5 - 393, accuracy: 0.0001)
        XCTAssertEqual(L.contentOffsetX(forScrubFraction: 0.5, zoomScale: 0.5, viewportWidth: 393, imagePixelWidth: 5050), 5050 * 0.25 - 196.5, accuracy: 0.0001)
    }

    func testDoodleMarkersMinWidth() {
        let m = L.doodleMarkers(strokeBounds: [CGRect(x: 1000, y: 0, width: 10, height: 10)], imagePixelWidth: 5000, trackWidth: 300)
        XCTAssertEqual(m.count, 1)
        XCTAssertEqual(m[0].upperBound - m[0].lowerBound, 3, accuracy: 0.0001)
        XCTAssertEqual(m[0].lowerBound, 60, accuracy: 0.0001)
    }

    func testDismissDecision() {
        XCTAssertEqual(L.dismissDecision(translationY: 130, velocityY: 0), .dismiss)
        XCTAssertEqual(L.dismissDecision(translationY: 60, velocityY: 900), .dismiss)
        XCTAssertEqual(L.dismissDecision(translationY: 60, velocityY: 300), .springBack)
    }

    func testCannotBeginDismissWhenZoomedOrDrawingOrHorizontal() {
        let down = CGPoint(x: 2, y: 30)
        XCTAssertTrue(L.canBeginDismissPan(isDrawing: false, zoomScale: 0.4, fit: 0.4, translation: down))
        XCTAssertFalse(L.canBeginDismissPan(isDrawing: true, zoomScale: 0.4, fit: 0.4, translation: down))
        XCTAssertFalse(L.canBeginDismissPan(isDrawing: false, zoomScale: 0.5, fit: 0.4, translation: down))
        XCTAssertFalse(L.canBeginDismissPan(isDrawing: false, zoomScale: 0.4, fit: 0.4, translation: CGPoint(x: 30, y: 2)))
        XCTAssertFalse(L.canBeginDismissPan(isDrawing: false, zoomScale: 0.4, fit: 0.4, translation: CGPoint(x: 0, y: -30)))
    }

    func testExportDefaultsWithoutDrawing() {
        XCTAssertEqual(L.defaultExportRange(hasDrawing: false), .view)
        XCTAssertEqual(L.defaultExportRange(hasDrawing: true), .doodle)
        XCTAssertEqual(L.availableExportRanges(hasDrawing: false), [.view, .full])
        XCTAssertEqual(L.availableExportRanges(hasDrawing: true), [.doodle, .view, .full])
        XCTAssertNil(L.exportRect(range: .doodle, imagePixelSize: image, visibleRect: CGRect(x: 0, y: 0, width: 100, height: 100), drawingBounds: nil, columns: []))
    }

    private var tenColumns: [ClosedRange<CGFloat>] {
        (0..<10).map { i in let x = 40 + CGFloat(i) * 160; return x...(x + 112) }
    }

    func testDoodleRectExpandsToThreeColumns() {
        let rect = L.exportRect(range: .doodle, imagePixelSize: image, visibleRect: .zero,
                                drawingBounds: CGRect(x: 50, y: 300, width: 40, height: 40), columns: tenColumns)
        XCTAssertEqual(rect, CGRect(x: 4, y: 0, width: 484 - 4, height: 1584))
    }

    func testDoodleRectFallbackPadding() {
        let rect = L.exportRect(range: .doodle, imagePixelSize: image, visibleRect: .zero,
                                drawingBounds: CGRect(x: 1000, y: 10, width: 100, height: 20), columns: [])
        XCTAssertEqual(rect, CGRect(x: 810, y: 0, width: 480, height: 1584))
    }

    func testViewRectIntersectsImage() {
        let rect = L.exportRect(range: .view, imagePixelSize: image, visibleRect: CGRect(x: 5000, y: -50, width: 300, height: 400),
                                drawingBounds: nil, columns: [])
        XCTAssertEqual(rect, CGRect(x: 5000, y: 0, width: 50, height: 350))
        XCTAssertEqual(L.exportRect(range: .full, imagePixelSize: image, visibleRect: .zero, drawingBounds: nil, columns: []),
                       CGRect(origin: .zero, size: image))
    }

    func testPreservedViewportKeepsCenterAndRelativeZoom() {
        let center = CGPoint(x: 2000, y: 800)
        let newFit: CGFloat = (393 - 32 - 26) / 1584
        let r = L.preservedViewport(oldCenterInImage: center, oldRelativeZoom: 2.5, newFit: newFit,
                                    newViewportSize: CGSize(width: 852, height: 393), imagePixelSize: image)
        XCTAssertEqual(r.zoom / newFit, 2.5, accuracy: 0.0001)
        XCTAssertEqual((r.contentOffset.x + 852 / 2) / r.zoom, center.x, accuracy: 0.01)
        XCTAssertEqual((r.contentOffset.y + 393 / 2) / r.zoom, center.y, accuracy: 0.01)
    }
}

final class ChuniChartColumnDetectorTests: XCTestCase {
    /// 4 列，每列 200 宽、间隙 40，起点 40；第 `noisyColumn` 列里插入窄黑缝
    private func makeImage(opaque: Bool, columnCount: Int = 4, noisyColumn: Int? = nil, columnFill: UIColor = UIColor(white: 0.5, alpha: 1), uniform: Bool = false) -> CGImage {
        let size = CGSize(width: 40 + CGFloat(columnCount) * 240, height: 200)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = opaque
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            if opaque {
                UIColor.black.setFill()
                ctx.fill(CGRect(origin: .zero, size: size))
            }
            if uniform {
                columnFill.setFill()
                ctx.fill(CGRect(origin: .zero, size: size))
                return
            }
            for i in 0..<columnCount {
                let x = 40 + CGFloat(i) * 240
                columnFill.setFill()
                ctx.fill(CGRect(x: x, y: 0, width: 200, height: 200))
                if i == noisyColumn {
                    UIColor.black.setFill()
                    ctx.fill(CGRect(x: x + 80, y: 0, width: 12, height: 200))
                    ctx.fill(CGRect(x: x + 140, y: 0, width: 8, height: 200))
                }
            }
        }.cgImage!
    }

    private func assertColumns(_ cols: [ClosedRange<CGFloat>], count: Int, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(cols.count, count, file: file, line: line)
        for (i, c) in cols.enumerated() where i < count {
            let x = 40 + CGFloat(i) * 240
            XCTAssertEqual(c.lowerBound, x, accuracy: 2, file: file, line: line)
            XCTAssertEqual(c.upperBound, x + 200, accuracy: 2, file: file, line: line)
        }
    }

    func testDetectsSyntheticColumns() {
        assertColumns(ChuniChartColumnDetector.columns(in: makeImage(opaque: true)), count: 4)
    }

    func testDetectsColumnsSeparatedByTransparentGaps() {
        // 线上合成的谱面图列间隙是透明的，列内部底色很暗（实测均亮度可低于间隙），只能靠透明度区分
        let img = makeImage(opaque: false, columnFill: UIColor(white: 0.02, alpha: 1))
        assertColumns(ChuniChartColumnDetector.columns(in: img), count: 4)
    }

    func testIgnoresNarrowDarkGapsInsideColumn() {
        assertColumns(ChuniChartColumnDetector.columns(in: makeImage(opaque: true, noisyColumn: 1)), count: 4)
        assertColumns(ChuniChartColumnDetector.columns(in: makeImage(opaque: false, noisyColumn: 2)), count: 4)
    }

    func testReturnsEmptyForUniformImage() {
        XCTAssertEqual(ChuniChartColumnDetector.columns(in: makeImage(opaque: true, uniform: true)), [])
        XCTAssertEqual(ChuniChartColumnDetector.columns(in: makeImage(opaque: true, columnFill: .black, uniform: true)), [])
        XCTAssertEqual(ChuniChartColumnDetector.columns(in: makeImage(opaque: true, columnCount: 1)), [])
    }
}

@MainActor
final class AppOrientationControllerTests: XCTestCase {
    func testPhoneDefaultsToPortrait() {
        let c = AppOrientationController(isPad: { false })
        XCTAssertFalse(c.allowsLandscape)
        XCTAssertEqual(c.supportedMask, .portrait)
    }

    func testPhoneAllowsLandscapeWhenEnabled() {
        let c = AppOrientationController(isPad: { false })
        c.setAllowsLandscape(true)
        XCTAssertTrue(c.allowsLandscape)
        XCTAssertEqual(c.supportedMask, .allButUpsideDown)
    }

    func testPadAlwaysAll() {
        let c = AppOrientationController(isPad: { true })
        XCTAssertEqual(c.supportedMask, .all)
        c.setAllowsLandscape(true)
        XCTAssertEqual(c.supportedMask, .all)
    }

    func testDisableRestoresPortrait() {
        let c = AppOrientationController(isPad: { false })
        c.setAllowsLandscape(true)
        c.setAllowsLandscape(false)
        XCTAssertFalse(c.allowsLandscape)
        XCTAssertEqual(c.supportedMask, .portrait)
    }
}
