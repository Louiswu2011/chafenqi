//
//  MaimaiPreviewResourceStore.swift
//  chafenqi
//
//  maimai 谱面预览的远程资源：availability、谱面文本（ETag 缓存）、音频（完整下载后落盘）。
//

import Foundation
import CryptoKit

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

struct MaimaiPreviewManifest: Decodable, Equatable {
    struct Skin: Decodable, Equatable {
        var version: String
        var url: String
        var size: Int
        var sha256: String
    }
    var minPlayerVersion: String?
    var skin: Skin?
}

actor MaimaiPreviewResourceStore {
    private let session: URLSession
    private let rootDirectory: URL
    private let supportDirectory: URL
    private let baseURL: URL
    private var availability: MaimaiPreviewAvailability?

    static var defaultRootDirectory: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("MaimaiChartPreview", isDirectory: true)
    }

    /// 皮肤包放在 Application Support（不会被系统清理，可再下载但体积较大）。
    static var defaultSupportDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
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
         supportDirectory: URL = MaimaiPreviewResourceStore.defaultSupportDirectory,
         baseURL: URL = MaimaiPreviewResourceStore.defaultBaseURL) {
        self.session = session
        self.rootDirectory = rootDirectory
        self.supportDirectory = supportDirectory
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

    // MARK: manifest & skin

    func fetchManifest() async throws -> MaimaiPreviewManifest {
        let data: Data
        let response: URLResponse
        do { (data, response) = try await session.data(for: request("manifest")) }
        catch { throw MaimaiPreviewError.network }
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { throw MaimaiPreviewError.network }
        guard let parsed = try? JSONDecoder().decode(MaimaiPreviewManifest.self, from: data) else {
            throw MaimaiPreviewError.badResponse
        }
        return parsed
    }

    private var skinRoot: URL { supportDirectory.appendingPathComponent("skin", isDirectory: true) }

    /// 本地已安装的最新皮肤版本目录。
    private func latestInstalledSkin() -> URL? {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: skinRoot.path)) ?? []
        let versions = names.filter { !$0.hasPrefix(".") }
        guard let best = versions.max(by: { $0.compare($1, options: .numeric) == .orderedAscending }) else { return nil }
        return skinRoot.appendingPathComponent(best, isDirectory: true)
    }

    /// `url` 以 `/` 开头时按 API 服务器根地址拼接，完整地址直接用。
    func resolveSkinURL(_ raw: String) -> URL? {
        URL(string: raw, relativeTo: baseURL)?.absoluteURL
    }

    /// 返回可用的皮肤目录；任何失败都回退到本地已有版本，再不行返回 nil（播放器用矢量画法）。
    func skinDirectory(onDownloading: (@Sendable () -> Void)? = nil) async -> URL? {
        guard let manifest = try? await fetchManifest(), let skin = manifest.skin else { return latestInstalledSkin() }
        let fm = FileManager.default
        let target = skinRoot.appendingPathComponent(skin.version, isDirectory: true)
        if fm.fileExists(atPath: target.path) { return target }
        guard let zipURL = resolveSkinURL(skin.url) else { return latestInstalledSkin() }

        onDownloading?()
        var req = URLRequest(url: zipURL)
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.timeoutInterval = 60
        let temp = skinRoot.appendingPathComponent(".tmp-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: temp) }
        do {
            let (data, response) = try await session.data(for: req)
            guard (response as? HTTPURLResponse)?.statusCode == 200, data.count == skin.size,
                  Self.sha256Hex(data) == skin.sha256.lowercased() else { return latestInstalledSkin() }
            let entries = try MaimaiSkinZip.entries(in: data)
            guard !entries.isEmpty else { return latestInstalledSkin() }
            try fm.createDirectory(at: temp, withIntermediateDirectories: true)
            for entry in entries { try entry.data.write(to: temp.appendingPathComponent(entry.name)) }
            if fm.fileExists(atPath: target.path) { try fm.removeItem(at: target) }
            try fm.moveItem(at: temp, to: target)
        } catch {
            return latestInstalledSkin()
        }
        // 删掉旧版本目录和遗留的临时目录。
        for name in (try? fm.contentsOfDirectory(atPath: skinRoot.path)) ?? [] where name != skin.version {
            try? fm.removeItem(at: skinRoot.appendingPathComponent(name))
        }
        return target
    }

    private static func sha256Hex(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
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

    private static func isCancellation(_ error: Error) -> Bool {
        error is CancellationError || (error as? URLError)?.code == .cancelled || Task.isCancelled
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
        catch { throw Self.isCancellation(error) ? CancellationError() : MaimaiPreviewError.network }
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
                    try Task.checkCancellation()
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
            if Self.isCancellation(error) { throw CancellationError() }
            throw (error as? MaimaiPreviewError) ?? MaimaiPreviewError.network
        }
        progress(1)
        return final
    }

    // MARK: player staging

    /// 把包里的播放器复制到 `<root>/player/`，以 `BUILD_INFO.json` 的 sha256 判断是否需要重拷。
    /// `skinDirectory` 非 nil 时再把皮肤复制到 `player/skin/`，用 `.skin-version` 标记（目录名）判断是否重拷。
    static func stagePlayer(from bundleDirectory: URL, into root: URL, skinDirectory: URL? = nil) throws -> URL {
        let fm = FileManager.default
        let target = root.appendingPathComponent("player", isDirectory: true)
        func sha(_ dir: URL) -> String? {
            guard let data = try? Data(contentsOf: dir.appendingPathComponent("BUILD_INFO.json")),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
            return obj["sha256"] as? String
        }
        let wanted = sha(bundleDirectory)
        if !(wanted != nil && sha(target) == wanted) {
            try fm.createDirectory(at: root, withIntermediateDirectories: true)
            if fm.fileExists(atPath: target.path) { try fm.removeItem(at: target) }
            try fm.copyItem(at: bundleDirectory, to: target)
        }
        if let skinDirectory {
            let version = skinDirectory.lastPathComponent
            let skinTarget = target.appendingPathComponent("skin", isDirectory: true)
            let marker = skinTarget.appendingPathComponent(".skin-version")
            if (try? String(contentsOf: marker, encoding: .utf8)) != version {
                if fm.fileExists(atPath: skinTarget.path) { try fm.removeItem(at: skinTarget) }
                try fm.copyItem(at: skinDirectory, to: skinTarget)
                try Data(version.utf8).write(to: marker)
            }
        }
        return target
    }
}
