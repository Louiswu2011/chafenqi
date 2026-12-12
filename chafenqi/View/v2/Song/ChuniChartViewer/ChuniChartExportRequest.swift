import UIKit
import PencilKit

/// 打开导出 Sheet 时的快照：涂鸦和「当前画面」范围在此刻固定，Sheet 打开期间不再变化。
struct ChuniChartExportRequest: Identifiable {
    let id = UUID()
    let drawing: PKDrawing
    let visibleRect: CGRect
}
