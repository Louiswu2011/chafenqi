//
//  MaimaiChartPreviewModel.swift
//  chafenqi
//
//  谱面预览原型（P2）的纯逻辑：URL 组装、type 映射、播放器消息解析。
//

import Foundation

struct MaimaiChartPreviewParams: Equatable {
    var musicId: Int
    /// 模型里的 type 字段，可以是 "SD"/"DX"/"standard" 等写法，组装 URL 时映射。
    var type: String
    var levelIndex: Int
    var debug: Bool = false

    /// 播放器只认 "SD" 或 "DX"。除 DX 之外的写法都按 SD 处理。
    static func playerType(from raw: String) -> String {
        raw.trimmingCharacters(in: .whitespaces).uppercased() == "DX" ? "DX" : "SD"
    }

    /// `index.html?musicId=..&type=..&levelIndex=..&fallback=sample[&debug=1]`，用于 `loadFileURL`。
    func makeURL(playerDirectory: URL) -> URL? {
        let index = playerDirectory.appendingPathComponent("index.html")
        guard var components = URLComponents(url: index, resolvingAgainstBaseURL: false) else { return nil }
        var items = [
            URLQueryItem(name: "musicId", value: String(musicId)),
            URLQueryItem(name: "type", value: Self.playerType(from: type)),
            URLQueryItem(name: "levelIndex", value: String(levelIndex)),
            URLQueryItem(name: "fallback", value: "sample"),
        ]
        if debug { items.append(URLQueryItem(name: "debug", value: "1")) }
        components.queryItems = items
        return components.url
    }
}

/// 播放器通过 `webkit.messageHandlers.chartPlayer` 发来的消息。
enum ChartPlayerMessage: Equatable {
    case ready
    case error(String)
    case close

    static func parse(_ body: Any) -> ChartPlayerMessage? {
        guard let dict = body as? [String: Any], let type = dict["type"] as? String else { return nil }
        switch type {
        case "ready":
            return .ready
        case "close":
            return .close
        case "error":
            let message = dict["message"] as? String ?? ""
            return .error(message.isEmpty ? "预览加载失败" : message)
        default:
            return nil
        }
    }
}
