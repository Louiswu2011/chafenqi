import SwiftUI
import UIKit

/// 底部滑块：缩略图和可见范围框。框内按下为相对拖动；框外按下先跳转，再继续跟手。
/// 只有这个子视图读取 `visibleFraction`，缩放滚动时外壳不会重算。
struct ChuniChartScrubber: View {
    let controller: ChuniChartCanvasController
    let thumbnail: UIImage?
    var height: CGFloat = 30
    @State private var dragStartCenter: CGFloat?

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let thumb = ChuniChartViewerLogic.thumbFrame(visible: controller.visibleFraction, trackWidth: width)
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(.white.opacity(0.06))
                if let thumbnail {
                    Image(uiImage: thumbnail)
                        .resizable()
                        .opacity(0.55)
                        .accessibilityHidden(true)
                }
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(.white.opacity(0.1))
                    .strokeBorder(.white.opacity(0.92), lineWidth: 2)
                    .frame(width: thumb.width)
                    .offset(x: thumb.x)
            }
            .clipShape(.rect(cornerRadius: 8, style: .continuous))
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard width > 0 else { return }
                        if dragStartCenter == nil {
                            if ChuniChartViewerLogic.isInsideThumb(locationX: value.startLocation.x, thumb: thumb) {
                                dragStartCenter = (controller.visibleFraction.lowerBound + controller.visibleFraction.upperBound) / 2
                            } else {
                                let jump = min(max(value.startLocation.x / width, 0), 1)
                                controller.scrub(to: jump)
                                // 靠近两端时跳转会被夹住，以实际中心为起点，避免拖动出现死区。
                                dragStartCenter = (controller.visibleFraction.lowerBound + controller.visibleFraction.upperBound) / 2
                            }
                        }
                        guard let start = dragStartCenter else { return }
                        controller.scrub(to: ChuniChartViewerLogic.relativeScrubFraction(
                            startCenter: start, translationX: value.translation.width, trackWidth: width))
                    }
                    .onEnded { _ in dragStartCenter = nil }
            )
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityLabel("谱面位置")
        .accessibilityValue(Text(controller.visibleFraction.lowerBound, format: .percent.precision(.fractionLength(0))))
        .accessibilityAdjustableAction { direction in
            let range = controller.visibleFraction
            let center = (range.lowerBound + range.upperBound) / 2
            let step: CGFloat = 0.1
            controller.scrub(to: direction == .increment ? center + step : center - step)
        }
    }
}
