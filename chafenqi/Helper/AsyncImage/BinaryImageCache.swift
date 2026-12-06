import CryptoKit
import UIKit

/// Serializes disk access and coordinates image requests across both cache categories.
actor BinaryImageCache {
    enum Category: String {
        case covers
        case charts
    }

    struct Download {
        let image: UIImage
        let data: Data?
    }

    private struct Entry {
        let size: Int64
        var lastAccessed: Date
    }

    /// The image and pending access times share a lock so a synchronous hit can
    /// record its use without waiting for disk work or racing with clear().
    private final class CoverMemory: @unchecked Sendable {
        private let lock = NSLock()
        private let images = NSCache<NSURL, UIImage>()
        private var accesses: [URL: Date] = [:]

        init() {
            images.countLimit = 200
        }

        func lookup(_ url: URL) -> (image: UIImage, scheduleFlush: Bool)? {
            lock.withLock {
                guard let image = images.object(forKey: url as NSURL) else { return nil }
                let scheduleFlush = accesses.isEmpty
                accesses[url] = Date()
                return (image, scheduleFlush)
            }
        }

        func insert(_ image: UIImage, for url: URL) {
            lock.withLock { images.setObject(image, forKey: url as NSURL) }
        }

        func takeAccesses() -> [URL: Date] {
            lock.withLock {
                let pending = accesses
                accesses.removeAll()
                return pending
            }
        }

        func clear() {
            lock.withLock {
                images.removeAllObjects()
                accesses.removeAll()
            }
        }
    }

    private struct Flight {
        let id: UUID
        let task: Task<UIImage, Error>
    }

    static let shared = BinaryImageCache(
        directory: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("BinaryImageCache", isDirectory: true)
    )

    private let directory: URL
    private let byteLimit: Int64
    private let files = FileManager.default
    private let covers = CoverMemory()
    private var inFlight: [URL: Flight] = [:]
    private var entries: [URL: Entry]?
    private var totalBytes: Int64 = 0

    init(directory: URL, byteLimit: Int64 = 256 * 1024 * 1024) {
        self.directory = directory
        self.byteLimit = byteLimit
    }

    nonisolated func fileURL(for url: URL, category: Category) -> URL {
        let hash = SHA256.hash(data: Data(url.absoluteString.utf8))
            .map { String(format: "%02x", $0) }.joined()
        return directory.appendingPathComponent(category.rawValue, isDirectory: true)
            .appendingPathComponent(hash, isDirectory: false)
    }

    nonisolated func cachedCover(for url: URL) -> UIImage? {
        guard let hit = covers.lookup(url) else { return nil }
        if hit.scheduleFlush {
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                await self?.flushCoverAccesses()
            }
        }
        return hit.image
    }

    func image(
        for url: URL,
        category: Category,
        download: @escaping @Sendable () async throws -> Download
    ) async throws -> UIImage {
        if category == .covers, let image = cachedCover(for: url) { return image }
        let file = fileURL(for: url, category: category)
        if let flight = inFlight[file] { return try await flight.task.value }
        if let image = read(file) {
            if category == .covers { covers.insert(image, for: url) }
            return image
        }

        let id = UUID()
        let task = Task {
            defer {
                if inFlight[file]?.id == id { inFlight[file] = nil }
            }
            let result = try await download()
            // A clear removes the flight before any of its results can be cached.
            if inFlight[file]?.id == id {
                if category == .covers { covers.insert(result.image, for: url) }
                if let data = result.data { write(data, to: file) }
            }
            return result.image
        }
        inFlight[file] = Flight(id: id, task: task)
        return try await task.value
    }

    func storedImage(for url: URL, category: Category) -> UIImage? {
        if category == .covers, let image = cachedCover(for: url) { return image }
        return read(fileURL(for: url, category: category))
    }

    func byteCount() -> Int64 {
        flushCoverAccesses()
        rebuildIndex()
        return totalBytes
    }

    func clear() throws {
        // Disk operations run on this actor without suspension, including the remove.
        inFlight.removeAll()
        covers.clear()
        entries = nil
        totalBytes = 0
        try removeIfPresent(directory)
    }

    func removeLegacyCache(in legacyDirectory: URL) {
        for suffix in ["", "-wal", "-shm"] {
            let file = legacyDirectory.appendingPathComponent("ImageCache.sqlite" + suffix, isDirectory: false)
            do {
                try removeIfPresent(file)
            } catch {
                print("[CacheController] Failed to remove legacy cache: \(error.localizedDescription)")
            }
        }
    }

    private func read(_ file: URL) -> UIImage? {
        do {
            let data = try Data(contentsOf: file)
            guard let image = UIImage(data: data) else {
                try removeIfPresent(file)
                forget(file)
                return nil
            }
            if entries != nil {
                update(file, entry: Entry(size: Int64(data.count), lastAccessed: Date()))
            }
            touch(file)
            return image
        } catch {
            if Self.isMissing(error) { forget(file) }
            return nil
        }
    }

    private func flushCoverAccesses() {
        for (url, accessed) in covers.takeAccesses() {
            let file = fileURL(for: url, category: .covers)
            if let entry = entries?[file], entry.lastAccessed > accessed { continue }
            touch(file, at: accessed)
        }
    }

    private func touch(_ file: URL, at date: Date = Date()) {
        do {
            try files.setAttributes([.modificationDate: date], ofItemAtPath: file.path)
            entries?[file]?.lastAccessed = date
        } catch {
            if Self.isMissing(error) { forget(file) }
        }
    }

    private func write(_ data: Data, to file: URL) {
        let size = Int64(data.count)
        guard size <= byteLimit else { return }
        let folder = file.deletingLastPathComponent()
        if entries == nil || !files.fileExists(atPath: folder.path) { rebuildIndex() }

        do {
            try files.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: file, options: .atomic)
            update(file, entry: Entry(size: size, lastAccessed: Date()))
            evictIfNeeded()
        } catch {
            print("[BinaryImageCache] Failed to write cache: \(error.localizedDescription)")
        }
    }

    private func rebuildIndex() {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey]
        entries = [:]
        totalBytes = 0
        for category in [Category.covers, .charts] {
            let folder = directory.appendingPathComponent(category.rawValue, isDirectory: true)
            let contents = try? files.contentsOfDirectory(
                at: folder, includingPropertiesForKeys: Array(keys), options: .skipsHiddenFiles
            )
            for file in contents ?? [] {
                guard let values = try? file.resourceValues(forKeys: keys),
                      values.isRegularFile == true, let size = values.fileSize else { continue }
                update(file, entry: Entry(size: Int64(size), lastAccessed: values.contentModificationDate ?? .distantPast))
            }
        }
    }

    private func update(_ file: URL, entry: Entry) {
        forget(file)
        entries?[file] = entry
        totalBytes += entry.size
    }

    private func forget(_ file: URL) {
        if let previous = entries?.removeValue(forKey: file) { totalBytes -= previous.size }
    }

    private func evictIfNeeded() {
        guard totalBytes > byteLimit else { return }
        flushCoverAccesses()
        guard totalBytes > byteLimit, let entries else { return }
        let oldestFirst = entries.sorted { $0.value.lastAccessed < $1.value.lastAccessed }
        for (file, _) in oldestFirst {
            guard totalBytes > byteLimit else { break }
            do {
                try removeIfPresent(file)
                forget(file)
            } catch {
                print("[BinaryImageCache] Failed to evict cache entry: \(error.localizedDescription)")
            }
        }
    }

    private func removeIfPresent(_ url: URL) throws {
        do {
            try files.removeItem(at: url)
        } catch where Self.isMissing(error) {
            return
        }
    }

    private static func isMissing(_ error: Error) -> Bool {
        guard let cocoa = error as? CocoaError else { return false }
        return cocoa.code == .fileNoSuchFile || cocoa.code == .fileReadNoSuchFile
    }
}
