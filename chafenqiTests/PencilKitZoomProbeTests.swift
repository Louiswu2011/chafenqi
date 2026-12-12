import XCTest
import UIKit
import PencilKit

/// 探测 PKCanvasView 在不同 zoomScale 下设置 PKDrawing 是否崩溃（IOSurface validation failed）。
/// 一次崩溃会终止整个测试进程，所以每次只测一个缩放值：用环境变量 `TEST_RUNNER_PK_ZOOM=0.35` 传入，
/// 由外部脚本逐值调用。未设置时跳过，不影响日常单测。
final class PencilKitZoomProbeTests: XCTestCase {
    @MainActor
    func testZoomProbe() async throws {
        guard let raw = ProcessInfo.processInfo.environment["PK_ZOOM"], let zoom = Double(raw) else {
            throw XCTSkip("PK_ZOOM not set")
        }
        let window = try XCTUnwrap(
            UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.windows.first }.first)
        let size = CGSize(width: 6850, height: 1968)
        let canvas = PKCanvasView(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
        canvas.drawingPolicy = .anyInput
        canvas.contentSize = size
        let content = UIView(frame: CGRect(origin: .zero, size: size))
        canvas.insertSubview(content, at: 0)
        canvas.minimumZoomScale = 0.1
        canvas.maximumZoomScale = 3
        canvas.delegate = nil
        window.addSubview(canvas)
        canvas.zoomScale = CGFloat(zoom)

        for x in [600.0, 3400, 6200] {
            var points: [PKStrokePoint] = []
            for i in 0..<12 {
                points.append(PKStrokePoint(
                    location: CGPoint(x: x + Double(i) * 20, y: 900 + Double(i % 3) * 15),
                    timeOffset: Double(i) * 0.01, size: CGSize(width: 6, height: 6),
                    opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2))
            }
            let path = PKStrokePath(controlPoints: points, creationDate: Date())
            let stroke = PKStroke(ink: PKInk(.pen, color: .white), path: path)
            canvas.drawing = PKDrawing(strokes: [stroke])
            try await Task.sleep(for: .milliseconds(300))
        }
        canvas.removeFromSuperview()
    }
}
