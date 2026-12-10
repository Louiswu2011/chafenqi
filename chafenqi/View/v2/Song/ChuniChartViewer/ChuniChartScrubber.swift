import SwiftUI
import UIKit

/// 底部滑块：缩略图、可见范围框、涂鸦位置标记。
/// 只有这个子视图读取 `visibleFraction`，缩放滚动时外壳不会重算。
struct ChuniChartScrubber: View {
    let controller: ChuniChartCanvasController
    let thumbnail: UIImage?
    var height: CGFloat = 30

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let thumb = ChuniChartViewerLogic.thumbFrame(visible: controller.visibleFraction, trackWidth: width)
            let markers = ChuniChartViewerLogic.doodleMarkers(
                strokeBounds: controller.strokeBounds, imagePixelWidth: controller.imagePixelSize.width, trackWidth: width)
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(.white.opacity(0.06))
                if let thumbnail {
                    Image(uiImage: thumbnail)
                        .resizable()
                        .opacity(0.55)
                        .accessibilityHidden(true)
                }
                ForEach(Array(markers.enumerated()), id: \.offset) { _, marker in
                    Capsule()
                        .fill(Color(uiColor: controller.inkColor))
                        .frame(width: marker.upperBound - marker.lowerBound, height: 4)
                        .offset(x: marker.lowerBound, y: height - 6)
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
                        controller.scrub(to: value.location.x / width)
                    }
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
