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

extension ChuniChartViewerItem {
    /// 例如 "Master 14.2"；常数为 0 时用等级字符串（`displayValue` 已处理），没有任何等级信息时只显示难度名。
    static func difficultyText(for option: SongDifficultyOption) -> String {
        option.displayValue == "-" ? option.fullName : "\(option.fullName) \(option.displayValue)"
    }

    /// 从歌曲详情的难度选项构造；颜色与难度条同一取色。
    init(image: UIImage, title: String, option: SongDifficultyOption) {
        self.init(
            image: image,
            title: title,
            difficultyText: Self.difficultyText(for: option),
            difficultyColor: SongGameTheme.chunithm.difficultyColor(for: option.levelIndex))
    }
}
