//
//  LogFilter.swift
//  chafenqi
//

import Foundation

/// 调试输出的级别筛选。DEBUG 只出现在「全部」里，ERROR 包含 critical。
enum LogFilter: String, CaseIterable, Identifiable {
    case all, info, warn, error

    var id: Self { self }

    var title: String {
        switch self {
        case .all: "全部"
        case .info: "INFO"
        case .warn: "WARN"
        case .error: "ERROR"
        }
    }

    func matches(_ level: Logger.LogLevel) -> Bool {
        switch self {
        case .all: true
        case .info: level == .info
        case .warn: level == .warning
        case .error: level == .error || level == .critical
        }
    }
}
