//
//  SettingsChartPreviewModel.swift
//  chafenqi
//

import Foundation
import Observation

/// 谱面预览设置页的资源状态：皮肤版本与体积、谱面/音频缓存体积。磁盘遍历与删除都在后台执行。
@MainActor
@Observable
final class SettingsChartPreviewModel {
    enum SkinDownloadResult {
        case installed, failed
    }

    private(set) var skinVersion: String?
    private(set) var skinSize: Int64 = 0
    private(set) var cacheSize: Int64 = 0
    private(set) var isDownloadingSkin = false
    private(set) var hasLoaded = false

    @ObservationIgnored private let rootDirectory: URL
    @ObservationIgnored private let supportDirectory: URL

    init(
        rootDirectory: URL = MaimaiPreviewResourceStore.defaultRootDirectory,
        supportDirectory: URL = MaimaiPreviewResourceStore.defaultSupportDirectory
    ) {
        self.rootDirectory = rootDirectory
        self.supportDirectory = supportDirectory
    }

    func refresh() async {
        let root = rootDirectory
        let support = supportDirectory
        let snapshot = await Task.detached(priority: .utility) {
            (
                MaimaiPreviewResourceStore.installedSkinVersion(supportDirectory: support),
                MaimaiPreviewResourceStore.installedSkinSize(supportDirectory: support),
                MaimaiPreviewResourceStore.chartCacheSize(rootDirectory: root)
            )
        }.value
        guard !Task.isCancelled else { return }
        (skinVersion, skinSize, cacheSize) = snapshot
        hasLoaded = true
    }

    func clearCache() async -> Bool {
        let root = rootDirectory
        let ok = await Task.detached(priority: .utility) {
            (try? MaimaiPreviewResourceStore.clearChartCache(rootDirectory: root)) != nil
        }.value
        await refresh()
        return ok
    }

    func deleteSkin() async -> Bool {
        let root = rootDirectory
        let support = supportDirectory
        let ok = await Task.detached(priority: .utility) {
            (try? MaimaiPreviewResourceStore.deleteSkin(supportDirectory: support, rootDirectory: root)) != nil
        }.value
        await refresh()
        return ok
    }

    /// 下载皮肤；`reinstall` 为 true 时先删除本地版本以强制重新下载。
    func downloadSkin(reinstall: Bool) async -> SkinDownloadResult {
        guard !isDownloadingSkin else { return .failed }
        isDownloadingSkin = true
        defer { isDownloadingSkin = false }
        if reinstall { _ = await deleteSkin() }
        let store = MaimaiPreviewResourceStore(rootDirectory: rootDirectory, supportDirectory: supportDirectory)
        let directory = await store.skinDirectory()
        await refresh()
        return directory == nil ? .failed : .installed
    }
}
