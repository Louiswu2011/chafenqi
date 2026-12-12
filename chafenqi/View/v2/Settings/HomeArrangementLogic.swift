//
//  HomeArrangementLogic.swift
//  chafenqi
//

import Foundation

/// 主页模块排序的默认值、是否默认的判断和模块说明。
enum HomeArrangementLogic {
    /// 与 `HomeView` 里 `settingsHomeArrangement` 的默认值一致。
    static let defaultModules = ["最近动态", "Rating分析", "出勤记录", "排行榜"]
    static let defaultArrangement = defaultModules.joined(separator: "|")

    static func isDefault(_ arrangement: String) -> Bool {
        arrangement == defaultArrangement
    }

    static func arrangement(from rows: [HomeModuleRow]) -> String {
        rows.map(\.name).joined(separator: "|")
    }

    static func summary(for module: String) -> String {
        switch module {
        case "最近动态": "最近几次游玩的曲目与成绩"
        case "Rating分析": "Rating 走势与 B30/B50 概览"
        case "出勤记录": "游玩日历与出勤统计"
        case "排行榜": "好友与全站排名"
        default: ""
        }
    }

    static func symbol(for module: String) -> String {
        switch module {
        case "最近动态": "clock.fill"
        case "Rating分析": "chart.line.uptrend.xyaxis"
        case "出勤记录": "calendar"
        case "排行榜": "trophy.fill"
        default: "square.grid.2x2.fill"
        }
    }
}
