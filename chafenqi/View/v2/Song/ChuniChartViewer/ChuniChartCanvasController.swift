import SwiftUI
import UIKit
import PencilKit

/// 查看器画布的 UIKit 状态与行为。画布（`PKCanvasView`）内容坐标 = 谱面图片像素（zoom 1 时 1pt = 1px），
/// 因此 `PKDrawing` 坐标也是像素坐标。
///
/// 用 `@Observable`：滑块只读 `visibleFraction`，滚动时只有滑块子视图会刷新，外壳不会被每帧触发。
@MainActor
@Observable
final class ChuniChartCanvasController: NSObject {
    // MARK: 对外状态
    private(set) var zoomScale: CGFloat = 1
    private(set) var fitScale: CGFloat = 1
    private(set) var visibleFraction: ClosedRange<CGFloat> = 0...1
    private(set) var hasDrawing = false
    private(set) var canUndo = false
    private(set) var canRedo = false
    private(set) var strokeBounds: [CGRect] = []
    private(set) var isDrawingMode = false
    /// 涂鸦笔的当前颜色，给滑块上的涂鸦标记使用。
    private(set) var inkColor: UIColor = ChuniChartCanvasController.defaultInkColor

    let imagePixelSize: CGSize

    // MARK: UIKit 对象
    @ObservationIgnored let canvas = PKCanvasView()
    @ObservationIgnored private let imageView = UIImageView()
    @ObservationIgnored private let toolPicker = PKToolPicker()
    @ObservationIgnored private(set) var viewport: CGSize = .zero
    @ObservationIgnored private var topBarHeight: CGFloat = 0
    @ObservationIgnored private var bottomBarHeight: CGFloat = 0
    @ObservationIgnored private var toolPickerObscuredHeight: CGFloat = 0
    /// 左右安全区（横屏刘海/灵动岛一侧）。取自 SwiftUI 布局而不是 `canvas.safeAreaInsets`，后者在旋转过程中还是旧值。
    @ObservationIgnored private var safeInsets: (left: CGFloat, right: CGFloat) = (0, 0)
    @ObservationIgnored private var hasLaidOut = false
    @ObservationIgnored private var isRelayouting = false
    /// 最近一次用户操作后的屏幕中心位置与相对缩放，旋转时据此还原（旋转过程中 bounds 已变，不能再读当前值）。
    @ObservationIgnored private var anchorCenter: CGPoint = .zero
    @ObservationIgnored private var anchorRelativeZoom: CGFloat = 1

    // MARK: 外壳回调
    @ObservationIgnored var onSingleTap: () -> Void = {}
    @ObservationIgnored var onDismissPanChanged: (CGFloat) -> Void = { _ in }
    @ObservationIgnored var onDismissPanEnded: (ChuniChartDismissDecision) -> Void = { _ in }

    @ObservationIgnored private var singleTap: UITapGestureRecognizer?
    @ObservationIgnored private var doubleTap: UITapGestureRecognizer?
    @ObservationIgnored private var dismissPan: UIPanGestureRecognizer?

    static let defaultInkColor = UIColor(red: 1, green: 59.0 / 255, blue: 48.0 / 255, alpha: 1) // #FF3B30

    init(image: UIImage) {
        imagePixelSize = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        super.init()
        configureCanvas(image: image)
        configureGestures()
        configureToolPicker()
    }

    // MARK: - 计算属性

    var drawing: PKDrawing { canvas.drawing }

    /// 可用区域（顶栏与底栏之间）的矩形，屏幕坐标。
    private var availableRect: CGRect {
        CGRect(x: 0, y: topBarHeight, width: viewport.width, height: max(0, viewport.height - topBarHeight - effectiveBottomHeight))
    }

    private var effectiveBottomHeight: CGFloat {
        isDrawingMode ? toolPickerObscuredHeight : bottomBarHeight
    }

    /// 屏幕点 → 图片像素点。`(point + contentOffset) / zoomScale`，不假设 inset 为 0。
    private func imagePoint(forScreenPoint p: CGPoint) -> CGPoint {
        let z = max(canvas.zoomScale, 0.0001)
        return CGPoint(x: (p.x + canvas.contentOffset.x) / z, y: (p.y + canvas.contentOffset.y) / z)
    }

    /// 浏览模式下上下栏之间的可见图片范围（像素坐标，已与图片求交）。「当前画面」导出用，不随涂鸦模式变化。
    var visibleRectInImage: CGRect {
        let z = max(canvas.zoomScale, 0.0001)
        let topLeft = imagePoint(forScreenPoint: CGPoint(x: 0, y: topBarHeight))
        let rect = CGRect(x: topLeft.x, y: topLeft.y,
                          width: viewport.width / z,
                          height: max(0, viewport.height - topBarHeight - bottomBarHeight) / z)
        return rect.intersection(CGRect(origin: .zero, size: imagePixelSize))
    }

    /// 可用区域中心对着的图片像素点。
    var centerInImage: CGPoint {
        imagePoint(forScreenPoint: CGPoint(x: availableRect.midX, y: availableRect.midY))
    }

    // MARK: - 配置

    private func configureCanvas(image: UIImage) {
        canvas.overrideUserInterfaceStyle = .dark
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.contentInsetAdjustmentBehavior = .never
        canvas.showsVerticalScrollIndicator = false
        canvas.showsHorizontalScrollIndicator = false
        canvas.bouncesZoom = true
        canvas.alwaysBounceVertical = false
        canvas.alwaysBounceHorizontal = false
        canvas.contentSize = imagePixelSize
        canvas.drawingPolicy = .anyInput
        canvas.drawingGestureRecognizer.isEnabled = false
        canvas.panGestureRecognizer.minimumNumberOfTouches = 1
        canvas.tool = PKInkingTool(.pen, color: Self.defaultInkColor, width: 6)
        canvas.delegate = self

        imageView.image = image
        imageView.contentMode = .scaleToFill
        imageView.isUserInteractionEnabled = false
        imageView.frame = CGRect(origin: .zero, size: imagePixelSize)
        canvas.insertSubview(imageView, at: 0)
    }

    private func configureGestures() {
        let double = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        double.numberOfTapsRequired = 2
        double.cancelsTouchesInView = false
        double.delegate = self
        canvas.addGestureRecognizer(double)
        doubleTap = double

        let single = UITapGestureRecognizer(target: self, action: #selector(handleSingleTap(_:)))
        single.cancelsTouchesInView = false
        single.require(toFail: double)
        single.delegate = self
        canvas.addGestureRecognizer(single)
        singleTap = single

        let pan = UIPanGestureRecognizer(target: self, action: #selector(handleDismissPan(_:)))
        pan.maximumNumberOfTouches = 1
        pan.delegate = self
        canvas.addGestureRecognizer(pan)
        dismissPan = pan
    }

    private func configureToolPicker() {
        toolPicker.showsDrawingPolicyControls = false
        toolPicker.colorUserInterfaceStyle = .dark
        toolPicker.selectedTool = canvas.tool
        toolPicker.addObserver(canvas)
        toolPicker.addObserver(self)
    }

    // MARK: - 布局

    /// 视口或上下栏高度变化后调用。`preserving` 为 true 时保持屏幕中心对着的谱面点和相对缩放（旋转）。
    func relayout(viewport newViewport: CGSize, topBarHeight top: CGFloat, bottomBarHeight bottom: CGFloat,
                  safeLeading: CGFloat = 0, safeTrailing: CGFloat = 0, preserving: Bool) {
        guard newViewport.width > 0, newViewport.height > 0, imagePixelSize.height > 0 else { return }
        isRelayouting = true
        defer { isRelayouting = false }

        let oldFit = fitScale
        viewport = newViewport
        topBarHeight = top
        bottomBarHeight = bottom
        safeInsets = (safeLeading, safeTrailing)
        let newFit = ChuniChartViewerLogic.fitZoomScale(
            imagePixelSize: imagePixelSize, viewportSize: newViewport, topBarHeight: top, bottomBarHeight: bottom)
        fitScale = newFit
        let range = ChuniChartViewerLogic.zoomRange(fit: newFit)
        canvas.minimumZoomScale = range.lowerBound
        canvas.maximumZoomScale = range.upperBound

        if !hasLaidOut {
            hasLaidOut = true
            canvas.zoomScale = newFit
            updateInsetsAndImageFrame()
            canvas.contentOffset = CGPoint(x: -canvas.contentInset.left, y: -canvas.contentInset.top)
        } else if preserving {
            let relative = oldFit > 0 ? anchorRelativeZoom : 1
            restoreViewport(center: anchorCenter, relativeZoom: relative, newFit: newFit)
        } else {
            // 仅上下栏高度变化：缩放按相对比例换算，位置保持中心。
            let relative = oldFit > 0 ? canvas.zoomScale / oldFit : 1
            restoreViewport(center: centerInImage, relativeZoom: relative, newFit: newFit)
        }
        zoomScale = canvas.zoomScale
        recordAnchor()
        publishVisibleFraction()
    }

    /// 先按相对缩放定缩放值并刷新 inset，再用真实 inset 算偏移（谱面开头/结尾落在安全区边缘）。
    private func restoreViewport(center: CGPoint, relativeZoom: CGFloat, newFit: CGFloat) {
        let zoomOnly = ChuniChartViewerLogic.preservedViewport(
            oldCenterInImage: center, oldRelativeZoom: relativeZoom, newFit: newFit,
            newViewportSize: viewport, imagePixelSize: imagePixelSize)
        canvas.zoomScale = zoomOnly.zoom
        updateInsetsAndImageFrame()
        let result = ChuniChartViewerLogic.preservedViewport(
            oldCenterInImage: center, oldRelativeZoom: relativeZoom, newFit: newFit,
            newViewportSize: viewport, imagePixelSize: imagePixelSize,
            insets: canvas.contentInset, screenCenter: CGPoint(x: availableRect.midX, y: availableRect.midY))
        canvas.contentOffset = result.contentOffset
    }

    /// 内容小于可用区域时用 inset 居中；顶栏、底栏（或工具选择器）高度计入上下 inset；横屏计入左右安全区。
    private func updateInsetsAndImageFrame() {
        let z = canvas.zoomScale
        let contentW = imagePixelSize.width * z
        let contentH = imagePixelSize.height * z
        let safe = safeInsets
        let usableH = max(0, viewport.height - topBarHeight - effectiveBottomHeight)
        let padX = max(0, (viewport.width - contentW) / 2)
        let padY = max(0, (usableH - contentH) / 2)
        let inset = UIEdgeInsets(
            top: topBarHeight + padY,
            left: max(safe.left, padX),
            bottom: effectiveBottomHeight + padY,
            right: max(safe.right, padX))
        if canvas.contentInset != inset { canvas.contentInset = inset }
        imageView.frame = CGRect(x: 0, y: 0, width: contentW, height: contentH)
    }

    /// 只改底部 inset（工具选择器出现/消失）时保持当前滚动位置，避免系统调整 offset 造成跳动。
    private func updateInsetsKeepingOffset() {
        let offset = canvas.contentOffset
        updateInsetsAndImageFrame()
        if canvas.contentOffset != offset { canvas.contentOffset = offset }
    }

    private func recordAnchor() {
        guard fitScale > 0, viewport.width > 0 else { return }
        anchorCenter = centerInImage
        anchorRelativeZoom = canvas.zoomScale / fitScale
    }

    private func publishVisibleFraction() {
        let fraction = ChuniChartViewerLogic.visibleFraction(
            contentOffsetX: canvas.contentOffset.x, zoomScale: canvas.zoomScale,
            viewportWidth: viewport.width, imagePixelWidth: imagePixelSize.width)
        if fraction != visibleFraction { visibleFraction = fraction }
    }

    // MARK: - 外壳调用

    func scrub(to fraction: CGFloat) {
        let z = canvas.zoomScale
        guard imagePixelSize.width * z > viewport.width else { return }
        let x = ChuniChartViewerLogic.contentOffsetX(
            forScrubFraction: fraction, zoomScale: z, viewportWidth: viewport.width, imagePixelWidth: imagePixelSize.width)
        canvas.setContentOffset(CGPoint(x: x, y: canvas.contentOffset.y), animated: false)
    }

    func toggleDoubleTapZoom(at pointInView: CGPoint) {
        let target = ChuniChartViewerLogic.doubleTapTargetScale(current: canvas.zoomScale, fit: fitScale)
        let anchorImage = imagePoint(forScreenPoint: pointInView)
        let animated = !UIAccessibility.isReduceMotionEnabled
        let apply = { [self] in
            canvas.zoomScale = target
            updateInsetsAndImageFrame()
            var offset = CGPoint(x: anchorImage.x * target - pointInView.x, y: anchorImage.y * target - pointInView.y)
            let inset = canvas.contentInset
            let size = canvas.contentSize
            offset.x = min(max(offset.x, -inset.left), max(size.width - viewport.width + inset.right, -inset.left))
            offset.y = min(max(offset.y, -inset.top), max(size.height - viewport.height + inset.bottom, -inset.top))
            canvas.contentOffset = offset
        }
        if animated {
            UIView.animate(withDuration: 0.3, delay: 0, options: [.curveEaseInOut, .allowUserInteraction], animations: apply)
        } else {
            apply()
        }
    }

    func setDrawingMode(_ on: Bool) {
        guard on != isDrawingMode else { return }
        isDrawingMode = on
        canvas.drawingGestureRecognizer.isEnabled = on
        canvas.panGestureRecognizer.minimumNumberOfTouches = on ? 2 : 1
        singleTap?.isEnabled = !on
        doubleTap?.isEnabled = !on
        dismissPan?.isEnabled = !on
        if on {
            canvas.becomeFirstResponder()
            toolPicker.setVisible(true, forFirstResponder: canvas)
        } else {
            toolPicker.setVisible(false, forFirstResponder: canvas)
            canvas.resignFirstResponder()
            toolPickerObscuredHeight = 0
        }
        updateInsetsKeepingOffset()
    }

    func undo() { canvas.undoManager?.undo(); refreshDrawingState() }
    func redo() { canvas.undoManager?.redo(); refreshDrawingState() }

    /// 工具选择器之外的清理：查看器关闭时调用。
    func tearDown() {
        toolPicker.setVisible(false, forFirstResponder: canvas)
        canvas.resignFirstResponder()
    }

    private func refreshDrawingState() {
        let drawing = canvas.drawing
        let has = !drawing.strokes.isEmpty
        if has != hasDrawing { hasDrawing = has }
        let bounds = drawing.strokes.map(\.renderBounds)
        if bounds != strokeBounds { strokeBounds = bounds }
        let undo = canvas.undoManager?.canUndo ?? false
        if undo != canUndo { canUndo = undo }
        let redo = canvas.undoManager?.canRedo ?? false
        if redo != canRedo { canRedo = redo }
        if let tool = canvas.tool as? PKInkingTool, tool.color != inkColor { inkColor = tool.color }
    }

    // MARK: - 手势

    @objc private func handleSingleTap(_ gesture: UITapGestureRecognizer) {
        guard !isDrawingMode else { return }
        onSingleTap()
    }

    @objc private func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
        guard !isDrawingMode else { return }
        toggleDoubleTapZoom(at: gesture.location(in: canvas.superview ?? canvas))
    }

    @objc private func handleDismissPan(_ gesture: UIPanGestureRecognizer) {
        let ty = max(0, gesture.translation(in: nil).y)
        switch gesture.state {
        case .began:
            canvas.isScrollEnabled = false
            onDismissPanChanged(ty)
        case .changed:
            onDismissPanChanged(ty)
        case .ended, .cancelled, .failed:
            canvas.isScrollEnabled = true
            let decision = gesture.state == .ended
                ? ChuniChartViewerLogic.dismissDecision(translationY: ty, velocityY: gesture.velocity(in: nil).y)
                : .springBack
            onDismissPanEnded(decision)
        default:
            break
        }
    }
}

// MARK: - 手势代理

extension ChuniChartCanvasController: UIGestureRecognizerDelegate {
    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard gestureRecognizer === dismissPan, let pan = gestureRecognizer as? UIPanGestureRecognizer else { return true }
        // 开始时位移还很小，用速度方向判断是否「向下为主」。
        return ChuniChartViewerLogic.canBeginDismissPan(
            isDrawing: isDrawingMode, zoomScale: canvas.zoomScale, fit: fitScale, translation: pan.velocity(in: nil))
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        // 下滑关闭、单击、双击都允许与 scrollView 自带手势同时识别；开始后由 handleDismissPan 关掉滚动。
        true
    }
}

// MARK: - PencilKit / UIScrollView 代理

extension ChuniChartCanvasController: PKCanvasViewDelegate, PKToolPickerObserver {
    func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
        refreshDrawingState()
        // UndoManager 的状态在回调之后才更新，下一轮再刷一次。
        Task { @MainActor [weak self] in self?.refreshDrawingState() }
    }

    func canvasViewDidEndUsingTool(_ canvasView: PKCanvasView) {
        refreshDrawingState()
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        publishVisibleFraction()
        if !isRelayouting, scrollView.bounds.size == viewport { recordAnchor() }
    }

    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        updateInsetsAndImageFrame()
        let z = scrollView.zoomScale
        if z != zoomScale { zoomScale = z }
        publishVisibleFraction()
        if !isRelayouting, scrollView.bounds.size == viewport { recordAnchor() }
    }

    func toolPickerFramesObscuredDidChange(_ toolPicker: PKToolPicker) {
        let obscured = toolPicker.frameObscured(in: canvas)
        let height = obscured.isNull ? 0 : max(0, canvas.bounds.maxY - obscured.minY)
        guard height != toolPickerObscuredHeight else { return }
        toolPickerObscuredHeight = isDrawingMode ? height : 0
        updateInsetsKeepingOffset()
    }

    func toolPickerSelectedToolDidChange(_ toolPicker: PKToolPicker) {
        if let tool = toolPicker.selectedTool as? PKInkingTool, tool.color != inkColor { inkColor = tool.color }
    }
}
