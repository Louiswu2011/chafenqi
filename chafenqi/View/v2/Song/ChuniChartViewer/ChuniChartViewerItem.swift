import SwiftUI
import UIKit

/// `fullScreenCover(item:)` 用的查看器入口数据。
struct ChuniChartViewerItem: Identifiable {
    let id = UUID()
    let image: UIImage
    let title: String            // 曲名
    let difficultyText: String   // 例如 "Master 14.2"
    let difficultyColor: Color   // 与歌曲详情难度条同一取色
}
