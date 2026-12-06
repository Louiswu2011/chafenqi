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
    /// 远程模式：谱面和音频来自服务器，URL 不带 `fallback=sample`，找不到时直接报错。
    var remote: Bool = false
    /// 远程模式下注入播放器的曲名。
    var title: String = ""
    /// false 时 URL 加 `audio=0`，播放器用静音时钟（时长取最后一个音符结束 + 1 秒）。
    var audio: Bool = true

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
        ]
        if !remote { items.append(URLQueryItem(name: "fallback", value: "sample")) }
        if !audio { items.append(URLQueryItem(name: "audio", value: "0")) }
        if debug || bench { items.append(URLQueryItem(name: "debug", value: "1")) }
        if bench { items.append(URLQueryItem(name: "bench", value: "1")) }
        if let scale { items.append(URLQueryItem(name: "scale", value: String(scale))) }
        components.queryItems = items
        return components.url
    }
}

/// 过渡做法：用 WKUserScript 把远程谱面塞进 v0.2.0 播放器的 `__chartPlayerData`。
/// 播放器阶段 3（WKURLSchemeHandler）完成后删除。
enum MaimaiChartPreviewInjection {
    static func script(title: String, musicId: Int, type: String, levelIndex: Int, audio: String, simai: String) -> String {
        func js(_ value: Any) -> String {
            let data = try? JSONSerialization.data(withJSONObject: [value], options: [.fragmentsAllowed])
            var s = data.flatMap { String(data: $0, encoding: .utf8) } ?? "[null]"
            s.removeFirst(); s.removeLast()   // strip the array brackets
            // JSON allows U+2028/2029 raw but older JS parsers do not; also keep "</script>" inert.
            return s.replacingOccurrences(of: "\u{2028}", with: "\\u2028")
                .replacingOccurrences(of: "\u{2029}", with: "\\u2029")
                .replacingOccurrences(of: "</", with: "<\\/")
        }
        let playerType = MaimaiChartPreviewParams.playerType(from: type)
        let key = "\(musicId)-\(playerType)-\(levelIndex)"
        return """
        (function(){
          var d = window.__chartPlayerData = window.__chartPlayerData || {};
          d.charts = d.charts || {};
          d.charts[\(js(key))] = { title: \(js(title)), musicId: \(musicId), type: \(js(playerType)), levelIndex: \(levelIndex), audio: \(js(audio)), simai: \(js(simai)), inote: \(levelIndex + 2) };
          var extra = [{ musicId: \(musicId), type: \(js(playerType)), levelIndex: \(levelIndex), chart: "charts/index.js", audio: \(js(audio)), title: \(js(title)) }];
          var list = extra.slice();
          Object.defineProperty(d, 'manifest', { configurable: true, enumerable: true,
            get: function(){ return list; }, set: function(v){ list = extra.concat(v || []); } });
        })();
        """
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

// MARK: 播放器开发服务器（仅 DEBUG 调用点使用，纯逻辑不受 DEBUG 限制）

/// UserDefaults 键：播放器开发服务器地址。
let chartPlayerDevURLKey = "chartPlayerDevURL"

/// 规范化开发服务器地址：去空白，补 `http://`，只接受 http/https 且有 host，保证以 `/` 结尾。
func normalizeDevServerURL(_ raw: String) -> URL? {
    var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty else { return nil }
    if !text.contains("://") { text = "http://" + text }
    guard let url = URL(string: text),
          let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
          let host = url.host, !host.isEmpty else { return nil }
    return text.hasSuffix("/") ? url : URL(string: text + "/")
}

/// 开发模式下注入 manifest 的音频地址（同源，开发服务器转发到后端）。
func chartPlayerDevAudioPath(musicId: Int) -> String { "/__audio/\(musicId)" }

/// 当前生效的开发服务器地址；Release 构建恒为 nil。
func currentChartPlayerDevURL() -> URL? {
    #if DEBUG
    return normalizeDevServerURL(UserDefaults.standard.string(forKey: chartPlayerDevURLKey) ?? "")
    #else
    return nil
    #endif
}
