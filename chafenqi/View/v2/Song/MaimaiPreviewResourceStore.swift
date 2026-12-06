//
//  MaimaiPreviewResourceStore.swift
//  chafenqi
//
//  maimai 谱面预览的远程资源：availability、谱面文本（ETag 缓存）、音频（完整下载后落盘）。
//

import Foundation

enum MaimaiPreviewError: Error, Equatable {
    /// 服务器上没有该谱面/音频（404）。
    case notFound
    /// 网络错误或服务器异常，可重试。
    case network
    /// 返回内容无法解析。
    case badResponse
}

struct MaimaiPreviewAvailability: Decodable, Equatable {
    struct Entry: Decodable, Equatable {
        var levels: [Int]
        var hasAudio: Bool?
    }
    var version: String?
    var charts: [String: Entry]

    func levels(musicId: Int) -> [Int]? { charts[String(musicId)]?.levels }
}

actor MaimaiPreviewResourceStore {
    private let session: URLSession
    private let rootDirectory: URL
    private let baseURL: URL
    private var availability: MaimaiPreviewAvailability?

    static var defaultRootDirectory: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("MaimaiChartPreview", isDirectory: true)
    }

    static var defaultBaseURL: URL {
        #if DEBUG
        // 验收用：`-chartPreviewBaseURL <url>` 覆盖服务器地址（模拟断网）。
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-chartPreviewBaseURL"), i + 1 < args.count, let url = URL(string: args[i + 1]) { return url }
        #endif
        return URL(string: SharedValues.apiServerAddress + "api/resource/maimai/preview/")!
    }

    init(session: URLSession = .shared,
         rootDirectory: URL = MaimaiPreviewResourceStore.defaultRootDirectory,
         baseURL: URL = MaimaiPreviewResourceStore.defaultBaseURL) {
        self.session = session
        self.rootDirectory = rootDirectory
        self.baseURL = baseURL
    }

    private func request(_ path: String) -> URLRequest {
        var req = URLRequest(url: baseURL.appendingPathComponent(path))
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.timeoutInterval = 30
        return req
    }

    // MARK: availability

    func fetchAvailability() async throws -> MaimaiPreviewAvailability {
        if let availability { return availability }
        let data: Data
        let response: URLResponse
        do { (data, response) = try await session.data(for: request("availability")) }
        catch { throw MaimaiPreviewError.network }
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { throw MaimaiPreviewError.network }
        guard let parsed = try? JSONDecoder().decode(MaimaiPreviewAvailability.self, from: data) else {
            throw MaimaiPreviewError.badResponse
        }
        availability = parsed
        return parsed
    }

    // MARK: chart

    func chartText(musicId: Int) async throws -> String {
        let dir = rootDirectory.appendingPathComponent("charts", isDirectory: true)
        let textURL = dir.appendingPathComponent("\(musicId).txt")
        let etagURL = dir.appendingPathComponent("\(musicId).etag")
        let cached = try? String(contentsOf: textURL, encoding: .utf8)
        let cachedETag = try? String(contentsOf: etagURL, encoding: .utf8)

        var req = request("chart/\(musicId)")
        if cached != nil, let cachedETag, !cachedETag.isEmpty {
            req.setValue(cachedETag, forHTTPHeaderField: "If-None-Match")
        }
        let data: Data
        let response: URLResponse
        do { (data, response) = try await session.data(for: req) }
        catch {
            if let cached { return cached }
            throw MaimaiPreviewError.network
        }
        guard let http = response as? HTTPURLResponse else { throw MaimaiPreviewError.network }
        switch http.statusCode {
        case 200:
            guard let text = String(data: data, encoding: .utf8) else { throw MaimaiPreviewError.badResponse }
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try? text.write(to: textURL, atomically: true, encoding: .utf8)
            if let etag = http.value(forHTTPHeaderField: "ETag") {
                try? etag.write(to: etagURL, atomically: true, encoding: .utf8)
            } else {
                try? FileManager.default.removeItem(at: etagURL)
            }
            return text
        case 304:
            if let cached { return cached }
            throw MaimaiPreviewError.network
        case 404:
            throw MaimaiPreviewError.notFound
        default:
            if let cached { return cached }
            throw MaimaiPreviewError.network
        }
    }

    // MARK: audio

    private static func fileExtension(forContentType type: String?) -> String {
        let t = (type ?? "").lowercased()
        if t.contains("mpeg") || t.contains("mp3") { return "mp3" }
        if t.contains("mp4") || t.contains("aac") || t.contains("m4a") { return "m4a" }
        if t.contains("wav") { return "wav" }
        if t.contains("ogg") { return "ogg" }
        return "mp3"
    }

    func audioFile(musicId: Int, progress: @escaping @Sendable (Double) -> Void) async throws -> URL {
        let dir = rootDirectory.appendingPathComponent("audio", isDirectory: true)
        let fm = FileManager.default
        if let existing = (try? fm.contentsOfDirectory(atPath: dir.path))?
            .first(where: { $0.hasPrefix("\(musicId).") && !$0.hasSuffix(".part") }) {
            progress(1)
            return dir.appendingPathComponent(existing)
        }
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)

        let bytes: URLSession.AsyncBytes
        let response: URLResponse
        do { (bytes, response) = try await session.bytes(for: request("audio/\(musicId)")) }
        catch { throw MaimaiPreviewError.network }
        guard let http = response as? HTTPURLResponse else { throw MaimaiPreviewError.network }
        if http.statusCode == 404 { throw MaimaiPreviewError.notFound }
        guard http.statusCode == 200 else { throw MaimaiPreviewError.network }

        let ext = Self.fileExtension(forContentType: http.value(forHTTPHeaderField: "Content-Type"))
        let final = dir.appendingPathComponent("\(musicId).\(ext)")
        let temp = dir.appendingPathComponent("\(musicId).\(UUID().uuidString).part")
        guard fm.createFile(atPath: temp.path, contents: nil), let handle = try? FileHandle(forWritingTo: temp) else {
            throw MaimaiPreviewError.network
        }
        let expected = http.expectedContentLength
        var received: Int64 = 0
        var buffer = Data()
        buffer.reserveCapacity(1 << 16)
        do {
            for try await byte in bytes {
                buffer.append(byte)
                if buffer.count >= 1 << 16 {
                    try handle.write(contentsOf: buffer)
                    received += Int64(buffer.count)
                    buffer.removeAll(keepingCapacity: true)
                    if expected > 0 { progress(min(0.99, Double(received) / Double(expected))) }
                }
            }
            if !buffer.isEmpty {
                try handle.write(contentsOf: buffer)
                received += Int64(buffer.count)
            }
            try handle.close()
            if expected > 0 && received != expected { throw MaimaiPreviewError.network }
            if received == 0 { throw MaimaiPreviewError.badResponse }
            if fm.fileExists(atPath: final.path) { try fm.removeItem(at: final) }
            try fm.moveItem(at: temp, to: final)
        } catch {
            try? handle.close()
            try? fm.removeItem(at: temp)
            throw (error as? MaimaiPreviewError) ?? MaimaiPreviewError.network
        }
        progress(1)
        return final
    }

    // MARK: player staging

    /// 把包里的播放器复制到 `<root>/player/`，以 `BUILD_INFO.json` 的 sha256 判断是否需要重拷。
    static func stagePlayer(from bundleDirectory: URL, into root: URL) throws -> URL {
        let fm = FileManager.default
        let target = root.appendingPathComponent("player", isDirectory: true)
        func sha(_ dir: URL) -> String? {
            guard let data = try? Data(contentsOf: dir.appendingPathComponent("BUILD_INFO.json")),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
            return obj["sha256"] as? String
        }
        let wanted = sha(bundleDirectory)
        if let wanted, sha(target) == wanted { return target }
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        if fm.fileExists(atPath: target.path) { try fm.removeItem(at: target) }
        try fm.copyItem(at: bundleDirectory, to: target)
        return target
    }
}
