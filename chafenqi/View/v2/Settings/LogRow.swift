//
//  LogRow.swift
//  chafenqi
//

import Foundation

/// 日志的展示模型：时间戳在读取时一次性格式化，`id` 用倒序后的下标，保证稳定且不重复。
struct LogRow: Identifiable, Equatable {
    let id: Int
    let level: Logger.LogLevel
    let time: String
    let message: String

    var copyText: String { "\(time) \(level.rawValue) \(message)" }

    /// 最新的在前。
    static func rows(from logs: [Logger.Log], timeZone: TimeZone = .current) -> [LogRow] {
        logs.reversed().enumerated().map { offset, log in
            LogRow(
                id: offset, level: log.level,
                time: SettingsLogic.logTimestamp(log.timestamp, timeZone: timeZone), message: log.message)
        }
    }
}
