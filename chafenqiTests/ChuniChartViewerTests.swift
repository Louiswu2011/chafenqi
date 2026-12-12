import XCTest
import UIKit
import PencilKit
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

    func testRelativeScrubFraction() {
        XCTAssertEqual(L.relativeScrubFraction(startCenter: 0.3, translationX: 30, trackWidth: 300), 0.4, accuracy: 0.0001)
        XCTAssertEqual(L.relativeScrubFraction(startCenter: 0.9, translationX: 60, trackWidth: 300), 1, accuracy: 0.0001)
        XCTAssertEqual(L.relativeScrubFraction(startCenter: 0.1, translationX: -60, trackWidth: 300), 0, accuracy: 0.0001)
        XCTAssertEqual(L.relativeScrubFraction(startCenter: 0.5, translationX: 10, trackWidth: 0), 0.5, accuracy: 0.0001)
    }

    func testIsInsideThumbWithHitSlop() {
        let thumb = (x: CGFloat(100), width: CGFloat(14))
        XCTAssertTrue(L.isInsideThumb(locationX: 95, thumb: thumb))
        XCTAssertTrue(L.isInsideThumb(locationX: 121, thumb: thumb))
        XCTAssertFalse(L.isInsideThumb(locationX: 91, thumb: thumb))
        XCTAssertFalse(L.isInsideThumb(locationX: 123, thumb: thumb))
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

    func testPreservedViewportNearStartPutsLeftEdgeAtLeftInset() {
        let newFit: CGFloat = (393 - 32 - 26) / 1584
        let insets = UIEdgeInsets(top: 32, left: 59, bottom: 26, right: 59)
        let r = L.preservedViewport(oldCenterInImage: CGPoint(x: 100, y: 800), oldRelativeZoom: 2.5, newFit: newFit,
                                    newViewportSize: CGSize(width: 852, height: 393), imagePixelSize: image, insets: insets)
        XCTAssertEqual(r.contentOffset.x, -59, accuracy: 0.0001)
    }

    func testPreservedViewportNearEndPutsRightEdgeAtRightInset() {
        let newFit: CGFloat = (393 - 32 - 26) / 1584
        let insets = UIEdgeInsets(top: 32, left: 59, bottom: 26, right: 59)
        let r = L.preservedViewport(oldCenterInImage: CGPoint(x: 5000, y: 800), oldRelativeZoom: 2.5, newFit: newFit,
                                    newViewportSize: CGSize(width: 852, height: 393), imagePixelSize: image, insets: insets)
        XCTAssertEqual(r.contentOffset.x, image.width * r.zoom - 852 + 59, accuracy: 0.0001)
    }

    func testPreservedViewportMiddleIgnoresInsets() {
        let newFit: CGFloat = (393 - 32 - 26) / 1584
        let insets = UIEdgeInsets(top: 32, left: 59, bottom: 26, right: 59)
        let r = L.preservedViewport(oldCenterInImage: CGPoint(x: 2500, y: 800), oldRelativeZoom: 2.5, newFit: newFit,
                                    newViewportSize: CGSize(width: 852, height: 393), imagePixelSize: image, insets: insets)
        XCTAssertEqual((r.contentOffset.x + 852 / 2) / r.zoom, 2500, accuracy: 0.01)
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

final class ChuniChartExportRendererTests: XCTestCase {
    /// 像素尺寸 1000×400、`scale = 3` 的纯色图（size = 333.33×133.33 pt）。
    private func makeImage(color: UIColor = .white) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 1000.0 / 3, height: 400.0 / 3), format: format)
        return renderer.image { ctx in
            color.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 1000.0 / 3, height: 400.0 / 3))
        }
    }

    /// 读取 (x, y) 处像素的 RGBA（0...255）。
    private func pixel(_ image: UIImage, x: Int, y: Int) -> (r: Int, g: Int, b: Int, a: Int) {
        var data = [UInt8](repeating: 0, count: 4)
        let space = CGColorSpaceCreateDeviceRGB()
        let ctx = CGContext(data: &data, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: space,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let cg = image.cgImage!
        ctx.draw(cg, in: CGRect(x: -x, y: -(cg.height - 1 - y), width: cg.width, height: cg.height))
        return (Int(data[0]), Int(data[1]), Int(data[2]), Int(data[3]))
    }

    private func blackStrokeDrawing() -> PKDrawing {
        let ink = PKInk(.pen, color: .black)
        let points = stride(from: CGFloat(200), through: 400, by: 10).enumerated().map { index, x in
            PKStrokePoint(location: CGPoint(x: x, y: 200), timeOffset: TimeInterval(index) * 0.01,
                          size: CGSize(width: 60, height: 60), opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2)
        }
        let path = PKStrokePath(controlPoints: points, creationDate: Date())
        return PKDrawing(strokes: [PKStroke(ink: ink, path: path)])
    }

    func testOutputPixelSizeMatchesRect() {
        let out = ChuniChartExportRenderer.render(image: makeImage(), drawing: PKDrawing(), rect: CGRect(x: 100, y: 0, width: 300, height: 400))
        XCTAssertEqual(out.cgImage?.width, 300)
        XCTAssertEqual(out.cgImage?.height, 400)
        XCTAssertEqual(out.scale, 1)
    }

    func testBackgroundIsBlackOutsideImage() {
        let out = ChuniChartExportRenderer.render(image: makeImage(), drawing: PKDrawing(), rect: CGRect(x: 800, y: 0, width: 400, height: 400))
        XCTAssertGreaterThan(pixel(out, x: 100, y: 200).r, 240)
        let outside = pixel(out, x: 300, y: 200)
        XCTAssertEqual(outside.r, 0)
        XCTAssertEqual(outside.g, 0)
        XCTAssertEqual(outside.b, 0)
    }

    /// 系统浅色外观下渲染黑色笔画，结果必须与屏幕（固定深色）一致：PencilKit 深色下把黑笔显示成白。
    func testInkKeepsDarkAppearanceColor() {
        var result: UIImage!
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            result = ChuniChartExportRenderer.render(
                image: makeImage(color: .black), drawing: blackStrokeDrawing(), rect: CGRect(x: 0, y: 0, width: 1000, height: 400))
        }
        let center = pixel(result, x: 300, y: 200)
        XCTAssertGreaterThan(center.r, 200, "黑笔在深色外观下应显示为浅色")
        XCTAssertGreaterThan(center.g, 200)
        XCTAssertGreaterThan(center.b, 200)
    }

    func testScaleMultipliesOutputSizeAndKeepsDrawingAligned() {
        let out = ChuniChartExportRenderer.render(
            image: makeImage(color: .black), drawing: blackStrokeDrawing(), rect: CGRect(x: 0, y: 0, width: 1000, height: 400), scale: 0.5)
        XCTAssertEqual(out.cgImage?.width, 500)
        XCTAssertEqual(out.cgImage?.height, 200)
        XCTAssertGreaterThan(pixel(out, x: 150, y: 100).r, 200)
        XCTAssertLessThan(pixel(out, x: 400, y: 20).r, 30)
    }
}

final class ChuniChartViewerItemTests: XCTestCase {
    private func option(constant: Double, level: String) -> SongDifficultyOption {
        SongDifficultyOption(levelIndex: 3, shortName: "MAS", fullName: "Master", levelString: level, constant: constant, charter: "")
    }

    func testDifficultyTextFromOption() {
        XCTAssertEqual(ChuniChartViewerItem.difficultyText(for: option(constant: 14.2, level: "14")), "Master 14.2")
    }

    func testDifficultyTextFallsBackToLevelStringWhenConstantIsZero() {
        XCTAssertEqual(ChuniChartViewerItem.difficultyText(for: option(constant: 0, level: "14+")), "Master 14+")
    }

    func testDifficultyTextWithoutAnyLevelIsJustName() {
        XCTAssertEqual(ChuniChartViewerItem.difficultyText(for: option(constant: 0, level: "")), "Master")
    }
}

@MainActor
final class ChuniChartCanvasDrawingModeTests: XCTestCase {
    private func makeController() -> ChuniChartCanvasController {
        let size = CGSize(width: 400, height: 200)
        let image = UIGraphicsImageRenderer(size: size).image { ctx in
            UIColor.gray.setFill(); ctx.fill(CGRect(origin: .zero, size: size))
        }
        return ChuniChartCanvasController(image: image)
    }

    private func mount(_ controller: ChuniChartCanvasController) -> UIWindow {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
        let host = UIViewController()
        window.rootViewController = host
        controller.canvas.frame = host.view.bounds
        host.view.addSubview(controller.canvas)
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
        return window
    }

    private var lastState = ""
    /// 画布此刻是否会接受手指笔画。
    private func canDraw(_ canvas: PKCanvasView, file: StaticString = #filePath, line: UInt = #line) -> Bool {
        let rec = canvas.drawingGestureRecognizer.isEnabled
        let policy = canvas.drawingPolicy == .anyInput
        var flag = true
        if #available(iOS 18.0, *) { flag = canvas.isDrawingEnabled }
        lastState = "recognizer=\(rec) policyAny=\(policy) isDrawingEnabled=\(flag)"
        return rec && policy && flag
    }

    func testBrowseModeBlocksDrawingBeforeMount() {
        let c = makeController()
        XCTAssertFalse(canDraw(c.canvas), lastState)
    }

    func testBrowseModeBlocksDrawingAfterMountingInWindow() {
        let c = makeController()
        let window = mount(c)
        XCTAssertFalse(canDraw(c.canvas), "mounted " + lastState)
        _ = window
    }

    func testBrowseModeBlocksDrawingAfterResponderChanges() {
        let c = makeController()
        let window = mount(c)
        _ = c.canvas.becomeFirstResponder()
        XCTAssertFalse(canDraw(c.canvas), "after becomeFirstResponder")
        _ = c.canvas.resignFirstResponder()
        XCTAssertFalse(canDraw(c.canvas), "after resignFirstResponder")
        _ = window
    }

    func testDrawingModeToggle() {
        let c = makeController()
        let window = mount(c)
        c.setDrawingMode(true)
        XCTAssertTrue(canDraw(c.canvas))
        c.setDrawingMode(false)
        XCTAssertFalse(canDraw(c.canvas), lastState)
        c.setDrawingMode(true)
        c.setDrawingMode(false)
        XCTAssertFalse(canDraw(c.canvas), lastState)
        _ = window
    }
}
