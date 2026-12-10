import SwiftUI
import UIKit
import PencilKit

/// 中二谱面全屏查看器：缩放、涂鸦、导出、横屏。由 `fullScreenCover(item:)` 展示。
struct ChuniChartViewer: View {
    let item: ChuniChartViewerItem

    /// 首次出现时才创建：`init` 在父视图每次重绘时都会跑，不能在里面建 `PKCanvasView` 和 `PKToolPicker`。
    @State private var controller: ChuniChartCanvasController?
    @State private var thumbnail: UIImage?
    @State private var barsVisible = true
    @State private var isDrawing = false
    @State private var hintVisible = false
    @State private var hintShown = false
    @State private var showCloseConfirm = false
    @State private var exportRequest: ChuniChartExportRequest?
    @State private var columns: [ClosedRange<CGFloat>]?
    @State private var dismissOffset: CGFloat = 0
    @State private var isClosing = false
    @State private var layout = ViewerLayout()
    @State private var lastViewport: CGSize?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isLandscape: Bool { layout.isLandscape }
    private var barAnimation: Animation? { reduceMotion ? nil : .easeInOut(duration: 0.25) }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            ZStack {
                if let controller {
                    ChuniChartCanvasView(
                        controller: controller,
                        onSingleTap: { setBars(!barsVisible) },
                        onDismissPanChanged: { dismissOffset = $0 },
                        onDismissPanEnded: handleDismissPanEnded
                    )
                    .ignoresSafeArea()
                }
            }
            .overlay(alignment: .top) {
                if barsVisible { topBar.transition(.move(edge: .top).combined(with: .opacity)) }
            }
            .overlay(alignment: .bottom) {
                if barsVisible && !isDrawing { bottomBar.transition(.move(edge: .bottom).combined(with: .opacity)) }
            }
            .overlay(alignment: .top) { hint }
            .offset(y: dismissOffset)
        }
        .environment(\.colorScheme, .dark)
        .statusBarHidden(!barsVisible || isLandscape)
        .persistentSystemOverlays(barsVisible ? .automatic : .hidden)
        .background {
            Color.clear.onGeometryChange(for: ViewerLayout.self) { proxy in
                ViewerLayout(
                    size: proxy.size,
                    safeTop: proxy.safeAreaInsets.top, safeBottom: proxy.safeAreaInsets.bottom,
                    safeLeading: proxy.safeAreaInsets.leading, safeTrailing: proxy.safeAreaInsets.trailing)
            } action: { applyLayout($0) }
        }
        .confirmationDialog("关闭后涂鸦不会保存", isPresented: $showCloseConfirm, titleVisibility: .visible) {
            Button("关闭", role: .destructive) { close(animated: true) }
            Button("取消", role: .cancel) {}
        }
        .sheet(item: $exportRequest) { request in
            ChuniChartExportSheet(image: item.image, request: request, columns: $columns)
        }
        .task { thumbnail = await Self.makeThumbnail(from: item.image) }
        .onAppear {
            if controller == nil {
                controller = ChuniChartCanvasController(image: item.image)
                // 布局回调可能早于控制器创建，补一次。
                if layout.size != .zero { applyLayout(layout) }
            }
            AppOrientationController.shared.setAllowsLandscape(true)
        }
        .onDisappear {
            controller?.tearDown()
            AppOrientationController.shared.setAllowsLandscape(false)
        }
        .accessibilityAction(.escape) { requestClose() }
    }

    // MARK: - 顶栏

    private var topBar: some View {
        HStack(spacing: 0) {
            leadingItems.frame(width: 132, alignment: .leading)
            titleView.frame(maxWidth: .infinity)
            trailingItems.frame(width: 132, alignment: .trailing)
        }
        .padding(.horizontal, 8)
        .frame(height: layout.topRowHeight)
        .background(.ultraThinMaterial)
        .overlay(alignment: .bottom) { Rectangle().fill(.white.opacity(0.12)).frame(height: 0.5) }
    }

    @ViewBuilder
    private var leadingItems: some View {
        if isDrawing {
            HStack(spacing: 2) {
                barIcon("撤销", systemImage: "arrow.uturn.backward") { controller?.undo() }
                    .disabled(!(controller?.canUndo ?? false))
                barIcon("重做", systemImage: "arrow.uturn.forward") { controller?.redo() }
                    .disabled(!(controller?.canRedo ?? false))
            }
        } else {
            Button("关闭") { requestClose() }
                .font(.body)
                .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                .padding(.leading, 6)
        }
    }

    @ViewBuilder
    private var trailingItems: some View {
        if isDrawing {
            Button("完成") { exitDrawing() }
                .font(.body.weight(.semibold))
                .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                .padding(.trailing, 6)
        } else {
            HStack(spacing: 0) {
                barIcon("旋转屏幕", systemImage: isLandscape ? "rectangle.portrait.rotate" : "rectangle.landscape.rotate") { rotate() }
                barIcon("涂鸦", systemImage: "pencil.tip.crop.circle") { enterDrawing() }
                barIcon("导出", systemImage: "square.and.arrow.up") { openExport() }
            }
        }
    }

    private func barIcon(_ label: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.title3)
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel(label)
    }

    @ViewBuilder
    private var titleView: some View {
        if isLandscape {
            HStack(spacing: 8) {
                Text(item.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                difficultyLabel
            }
            .accessibilityElement(children: .combine)
        } else {
            VStack(spacing: 1) {
                Text(item.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                difficultyLabel
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var difficultyLabel: some View {
        HStack(spacing: 4) {
            Circle().fill(item.difficultyColor).frame(width: 7, height: 7).accessibilityHidden(true)
            Text(item.difficultyText)
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    // MARK: - 底栏与提示

    @ViewBuilder
    private var bottomBar: some View {
        if let controller {
            scrubberBar(controller)
        }
    }

    private func scrubberBar(_ controller: ChuniChartCanvasController) -> some View {
        ChuniChartScrubber(controller: controller, thumbnail: thumbnail, height: layout.scrubberHeight)
            .padding(.horizontal, 16)
            .padding(.top, layout.bottomTopPadding)
            .padding(.bottom, max(layout.safeBottom, 10) - layout.safeBottom)
            .frame(maxWidth: .infinity)
            .background(.ultraThinMaterial)
            .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.12)).frame(height: 0.5) }
    }

    @ViewBuilder
    private var hint: some View {
        if hintVisible {
            Text("单指涂鸦 · 双指缩放和移动")
                .font(.footnote.weight(.medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(.regularMaterial, in: .capsule)
                .padding(.top, layout.topRowHeight + 8)
                .transition(.opacity)
                .allowsHitTesting(false)
                .accessibilityAddTraits(.updatesFrequently)
        }
    }

    // MARK: - 行为

    private func setBars(_ visible: Bool) {
        guard !isDrawing || visible else { return }
        withAnimation(barAnimation) { barsVisible = visible }
    }

    private func enterDrawing() {
        withAnimation(barAnimation) {
            barsVisible = true
            isDrawing = true
        }
        controller?.setDrawingMode(true)
        guard !hintShown else { return }
        hintShown = true
        withAnimation(barAnimation) { hintVisible = true }
        Task {
            try? await Task.sleep(for: .seconds(2.4))
            withAnimation(barAnimation) { hintVisible = false }
        }
    }

    private func exitDrawing() {
        controller?.setDrawingMode(false)
        withAnimation(barAnimation) { isDrawing = false }
    }

    private func rotate() {
        let landscape = isLandscape
        Task { await AppOrientationController.shared.request(landscape ? .portrait : .landscapeRight) }
    }

    private func openExport() {
        if isDrawing { exitDrawing() }
        guard let controller else { return }
        exportRequest = ChuniChartExportRequest(drawing: controller.drawing, visibleRect: controller.visibleRectInImage)
    }

    private func requestClose() {
        if controller?.hasDrawing == true {
            showCloseConfirm = true
        } else {
            close(animated: true)
        }
    }

    private func handleDismissPanEnded(_ decision: ChuniChartDismissDecision) {
        switch decision {
        case .springBack:
            withAnimation(reduceMotion ? nil : .spring(duration: 0.3)) { dismissOffset = 0 }
        case .dismiss:
            if controller?.hasDrawing == true {
                withAnimation(reduceMotion ? nil : .spring(duration: 0.3)) { dismissOffset = 0 }
                showCloseConfirm = true
            } else {
                close(animated: false)
            }
        }
    }

    /// 先把允许方向改回竖屏并转回竖屏，再收起 cover，避免 App 停在横屏。
    private func close(animated: Bool) {
        guard !isClosing else { return }
        isClosing = true
        let wasLandscape = isLandscape
        Task {
            controller?.tearDown()
            AppOrientationController.shared.setAllowsLandscape(false)
            if wasLandscape { await AppOrientationController.shared.request(.portrait) }
            var transaction = Transaction()
            transaction.disablesAnimations = !animated
            withTransaction(transaction) { dismiss() }
        }
    }

    private func applyLayout(_ new: ViewerLayout) {
        layout = new
        let viewport = new.viewport
        let preserving = lastViewport != nil && lastViewport != viewport
        lastViewport = viewport
        controller?.relayout(
            viewport: viewport, topBarHeight: new.topBarHeight, bottomBarHeight: new.bottomBarHeight,
            safeLeading: new.safeLeading, safeTrailing: new.safeTrailing, preserving: preserving)
    }

    // MARK: - 缩略图

    /// 打开时生成一次：宽 = 屏幕长边 × scale，拉伸铺满滑块（滑块比例与谱面不同）。
    private static func makeThumbnail(from image: UIImage) async -> UIImage? {
        let scale = await MainActor.run { UIScreen.main.scale }
        let longest = await MainActor.run { max(UIScreen.main.bounds.width, UIScreen.main.bounds.height) }
        return await Task.detached(priority: .utility) {
            let size = CGSize(width: longest * scale, height: 30 * scale)
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            format.opaque = true
            return UIGraphicsImageRenderer(size: size, format: format).image { _ in
                image.draw(in: CGRect(origin: .zero, size: size))
            }
        }.value
    }
}

/// 视口与各栏高度（取自原型：竖屏顶栏 44pt、底栏 10 + 30pt；横屏顶栏 32pt、底栏 6 + 26pt）。
struct ViewerLayout: Equatable {
    var size: CGSize = .zero
    var safeTop: CGFloat = 0
    var safeBottom: CGFloat = 0
    var safeLeading: CGFloat = 0
    var safeTrailing: CGFloat = 0

    var viewport: CGSize {
        CGSize(width: size.width + safeLeading + safeTrailing, height: size.height + safeTop + safeBottom)
    }
    var isLandscape: Bool { size.width > size.height }
    var topRowHeight: CGFloat { isLandscape ? 32 : 44 }
    var topBarHeight: CGFloat { safeTop + topRowHeight }
    var scrubberHeight: CGFloat { isLandscape ? 26 : 30 }
    var bottomTopPadding: CGFloat { isLandscape ? 6 : 10 }
    var bottomBarHeight: CGFloat { bottomTopPadding + scrubberHeight + max(safeBottom, 10) }
}

#Preview {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    let image = UIGraphicsImageRenderer(size: CGSize(width: 5050, height: 1584), format: format).image { ctx in
        UIColor(white: 0.08, alpha: 1).setFill()
        ctx.fill(CGRect(x: 0, y: 0, width: 5050, height: 1584))
        for column in 0..<10 {
            UIColor(hue: CGFloat(column) / 10, saturation: 0.5, brightness: 0.6, alpha: 1).setFill()
            ctx.fill(CGRect(x: 40 + column * 160, y: 40, width: 112, height: 1504))
        }
    }
    return ChuniChartViewer(item: ChuniChartViewerItem(
        image: image, title: "Lumina Drift", difficultyText: "Master 14.2", difficultyColor: .purple))
}
