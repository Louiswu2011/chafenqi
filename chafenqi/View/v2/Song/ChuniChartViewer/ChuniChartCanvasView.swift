import SwiftUI
import UIKit

/// `ChuniChartCanvasController` 的 SwiftUI 承载。控制器是 `@Observable`，这里只持有引用、不读取任何属性，
/// 所以滚动缩放不会触发这个 representable 重新计算。
struct ChuniChartCanvasView: UIViewRepresentable {
    let controller: ChuniChartCanvasController
    var onSingleTap: () -> Void
    var onDismissPanChanged: (CGFloat) -> Void
    var onDismissPanEnded: (ChuniChartDismissDecision) -> Void

    func makeUIView(context: Context) -> UIView {
        // 外面包一层容器：SwiftUI 对容器布局，画布自身的 bounds 由 UIKit 约束撑满。
        let container = DrawingStateContainerView()
        container.onDidMoveToWindow = { [weak controller] in controller?.applyDrawingState() }
        container.backgroundColor = .clear
        let canvas = controller.canvas
        canvas.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(canvas)
        NSLayoutConstraint.activate([
            canvas.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            canvas.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            canvas.topAnchor.constraint(equalTo: container.topAnchor),
            canvas.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])
        return container
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        controller.onSingleTap = onSingleTap
        controller.onDismissPanChanged = onDismissPanChanged
        controller.onDismissPanEnded = onDismissPanEnded
        controller.applyDrawingState()
    }
}

/// 画布进入窗口后 PencilKit 可能重置绘制识别器，这里在进入窗口时让控制器重新套用状态。
final class DrawingStateContainerView: UIView {
    var onDidMoveToWindow: (() -> Void)?
    override func didMoveToWindow() {
        super.didMoveToWindow()
        onDidMoveToWindow?()
    }
}
