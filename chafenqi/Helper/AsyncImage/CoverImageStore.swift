//
//  CoverImageStore.swift
//  chafenqi
//

import UIKit
import CoreData

/// Process-wide cover loader: memory cache -> Core Data disk cache -> network, with in-flight request merging.
actor CoverImageStore {
    typealias Downloader = @Sendable (URL) async throws -> Data

    static let shared = CoverImageStore()

    private static let entityName = "CoverCache"

    private let injectedContainer: NSPersistentContainer?
    private let downloader: Downloader
    // NSCache is thread-safe; kept nonisolated so views can read it synchronously.
    private nonisolated(unsafe) let memory: NSCache<NSURL, UIImage> = {
        let c = NSCache<NSURL, UIImage>()
        c.countLimit = 200
        return c
    }()
    private var inFlight: [URL: Task<UIImage?, Never>] = [:]

    /// `container` defaults to `CacheController.shared.container` (resolved lazily).
    init(container: NSPersistentContainer? = nil, downloader: Downloader? = nil) {
        self.injectedContainer = container
        self.downloader = downloader ?? { url in try await URLSession.shared.data(from: url).0 }
    }

    nonisolated func cachedImage(for url: URL) -> UIImage? {
        memory.object(forKey: url as NSURL)
    }

    func storedImage(for url: URL) async -> UIImage? {
        let container = injectedContainer ?? CacheController.shared.container
        return await Self.readDisk(container: container, key: url.absoluteString)
    }

    func image(for url: URL) async -> UIImage? {
        if let hit = memory.object(forKey: url as NSURL) { return hit }
        if let task = inFlight[url] { return await task.value }
        let task = Task { await self.load(url) }
        inFlight[url] = task
        let result = await task.value
        inFlight[url] = nil
        return result
    }

    private func load(_ url: URL) async -> UIImage? {
        let container = injectedContainer ?? CacheController.shared.container
        let key = url.absoluteString

        if let image = await Self.readDisk(container: container, key: key) {
            memory.setObject(image, forKey: url as NSURL)
            return image
        }

        guard let data = try? await downloader(url), let image = UIImage(data: data) else { return nil }
        memory.setObject(image, forKey: url as NSURL)
        await Self.writeDisk(container: container, key: key, data: data)
        return image
    }

    private static func readDisk(container: NSPersistentContainer, key: String) async -> UIImage? {
        await withCheckedContinuation { cont in
            let context = container.newBackgroundContext()
            context.perform {
                let request = NSFetchRequest<NSManagedObject>(entityName: entityName)
                request.predicate = NSPredicate(format: "imageUrl == %@", key)
                request.fetchLimit = 1
                let data = (try? context.fetch(request))?.first?.value(forKey: "image") as? Data
                cont.resume(returning: data.flatMap { UIImage(data: $0) })
            }
        }
    }

    private static func writeDisk(container: NSPersistentContainer, key: String, data: Data) async {
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            let context = container.newBackgroundContext()
            context.perform {
                let request = NSFetchRequest<NSManagedObject>(entityName: entityName)
                request.predicate = NSPredicate(format: "imageUrl == %@", key)
                request.fetchLimit = 1
                if ((try? context.count(for: request)) ?? 0) == 0 {
                    let row = NSEntityDescription.insertNewObject(forEntityName: entityName, into: context)
                    row.setValue(key, forKey: "imageUrl")
                    row.setValue(data, forKey: "image")
                    do { try context.save() } catch {
                        print("[CoverImageStore] Failed to save cache: \(error.localizedDescription)")
                    }
                }
                cont.resume()
            }
        }
    }
}
