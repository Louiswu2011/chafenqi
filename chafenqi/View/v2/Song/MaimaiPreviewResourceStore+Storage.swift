//
//  MaimaiPreviewResourceStore+Storage.swift
//  chafenqi
//
//  谱面预览的磁盘占用统计与清理（设置页使用）。
//  目录结构：
//    <rootDirectory>/charts   谱面文本与 ETag
//    <rootDirectory>/audio    音频与 .part 临时文件
//    <rootDirectory>/player   播放器 staging（含 player/skin 的皮肤副本），不属于缓存，不清理
//    <supportDirectory>/skin/<version>  已安装的皮肤包
//  这些都是同步的 static 函数，磁盘遍历请从后台调用（见 `SettingsChartPreviewModel`）。
//

import Foundation

extension MaimaiPreviewResourceStore {
    /// 清空缓存时会删除的子目录；其余（播放器 staging 等）一律保留。
    private static let cacheSubdirectories = ["charts", "audio"]

    /// 目录内所有文件占用的磁盘空间（字节）；目录不存在时为 0。
    static func directorySize(at url: URL) -> Int64 {
        let keys: [URLResourceKey] = [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .isRegularFileKey]
        guard let enumerator = FileManager.default.enumerator(
            at: url, includingPropertiesForKeys: keys, options: []) else { return 0 }
        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            guard let values = try? fileURL.resourceValues(forKeys: Set(keys)),
                  values.isRegularFile == true else { continue }
            total += Int64(values.totalFileAllocatedSize ?? values.fileAllocatedSize ?? 0)
        }
        return total
    }

    /// 谱面与音频缓存的体积。
    static func chartCacheSize(rootDirectory: URL) -> Int64 {
        cacheSubdirectories.reduce(0) { $0 + directorySize(at: rootDirectory.appendingPathComponent($1, isDirectory: true)) }
    }

    /// 清空谱面与音频缓存，不动播放器 staging 与皮肤。
    static func clearChartCache(rootDirectory: URL) throws {
        let fm = FileManager.default
        for name in cacheSubdirectories {
            let dir = rootDirectory.appendingPathComponent(name, isDirectory: true)
            if fm.fileExists(atPath: dir.path) { try fm.removeItem(at: dir) }
        }
    }

    private static func skinRoot(supportDirectory: URL) -> URL {
        supportDirectory.appendingPathComponent("skin", isDirectory: true)
    }

    /// 已安装的最新皮肤版本目录名（按数字顺序比较，忽略以 `.` 开头的临时目录）。
    static func installedSkinVersion(supportDirectory: URL) -> String? {
        let names = (try? FileManager.default.contentsOfDirectory(
            atPath: skinRoot(supportDirectory: supportDirectory).path)) ?? []
        return names.filter { !$0.hasPrefix(".") }
            .max { $0.compare($1, options: .numeric) == .orderedAscending }
    }

    /// 皮肤目录的总体积（即删除皮肤能释放的空间）。
    static func installedSkinSize(supportDirectory: URL) -> Int64 {
        directorySize(at: skinRoot(supportDirectory: supportDirectory))
    }

    /// 删除已安装的皮肤，同时删除 staging 目录里的皮肤副本，否则播放器仍会读到旧皮肤。
    static func deleteSkin(supportDirectory: URL, rootDirectory: URL) throws {
        let fm = FileManager.default
        let installed = skinRoot(supportDirectory: supportDirectory)
        if fm.fileExists(atPath: installed.path) { try fm.removeItem(at: installed) }
        let staged = rootDirectory.appendingPathComponent("player/skin", isDirectory: true)
        if fm.fileExists(atPath: staged.path) { try fm.removeItem(at: staged) }
    }
}
