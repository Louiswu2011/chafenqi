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
    /// 自动测速模式：URL 加 `bench=1`（播放器只在 debug=1 时认，所以同时带 debug=1）。
    var bench: Bool = false
    /// 渲染倍率上限，nil 时用播放器默认值。
    var scale: Double? = nil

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
        if debug || bench { items.append(URLQueryItem(name: "debug", value: "1")) }
        if bench { items.append(URLQueryItem(name: "bench", value: "1")) }
        if let scale { items.append(URLQueryItem(name: "scale", value: String(scale))) }
        components.queryItems = items
        return components.url
    }
}

/// 播放器通过 `webkit.messageHandlers.chartPlayer` 发来的消息。
enum ChartPlayerMessage: Equatable {
    case ready
    case error(String)
    case close
    /// 自动测速报告，已序列化成一行 JSON（键排序）。
    case bench(String)

    static func parse(_ body: Any) -> ChartPlayerMessage? {
        guard let dict = body as? [String: Any], let type = dict["type"] as? String else { return nil }
        switch type {
        case "ready":
            return .ready
        case "close":
            return .close
        case "bench":
            guard let report = dict["report"], JSONSerialization.isValidJSONObject(report),
                  let data = try? JSONSerialization.data(withJSONObject: report, options: [.sortedKeys]),
                  let json = String(data: data, encoding: .utf8) else { return nil }
            return .bench(json)
        case "error":
            let message = dict["message"] as? String ?? ""
            return .error(message.isEmpty ? "预览加载失败" : message)
        default:
            return nil
        }
    }
}
