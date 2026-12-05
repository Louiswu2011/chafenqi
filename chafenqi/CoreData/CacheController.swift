//
//  CacheController.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/5/8.
//

import Foundation
import CoreData

class CacheController: ObservableObject {
    static let shared = CacheController()
    
    var container = NSPersistentContainer(name: "ImageCache")
    
    init() {
        print("[CacheController] Initializing persistent stores...")
        container.loadPersistentStores { (storeDescription, error) in
            if let error = error as NSError? {
                fatalError("[CacheController] Container load failed: \(error)")
            }
            print("[CacheController] Loaded store: \(storeDescription.description)")
        }
        print(container.viewContext.name ?? "no name")
    }
    
    func getCacheSize() -> String {
        let storeURLs = container.persistentStoreCoordinator.persistentStores.compactMap(\.url)
        do {
            let byteSize = try Self.cacheByteCount(storeURLs: storeURLs)
            guard byteSize != 0 else { return "0 KB" }
            let formatter = ByteCountFormatter()
            formatter.countStyle = .file
            return formatter.string(fromByteCount: byteSize)
        } catch {
            print("[CacheController] Failed to calculate cache size: \(error.localizedDescription)")
            return "加载出错"
        }
    }

    static func cacheByteCount(storeURLs: [URL]) throws -> Int64 {
        try storeURLs.reduce(into: 0) { total, url in
            for suffix in ["", "-wal", "-shm"] {
                do {
                    let attributes = try FileManager.default.attributesOfItem(atPath: url.path + suffix)
                    total += (attributes[.size] as? NSNumber)?.int64Value ?? 0
                } catch {
                    let fileError = error as NSError
                    let fileIsMissing = fileError.domain == NSCocoaErrorDomain
                        && [NSFileNoSuchFileError, NSFileReadNoSuchFileError].contains(fileError.code)
                    // SQLite may remove its sidecars during a checkpoint.
                    if suffix.isEmpty || !fileIsMissing { throw error }
                }
            }
        }
    }

    func clearCache() {
        do {
            let deleteRequests = [NSBatchDeleteRequest(fetchRequest: CoverCache.fetchRequest()), NSBatchDeleteRequest(fetchRequest: ChartCache.fetchRequest())]
            for request in deleteRequests {
                request.resultType = .resultTypeObjectIDs
                let batchDelete = try container.viewContext.execute(request) as? NSBatchDeleteResult
                guard let deleteResult = batchDelete?.result as? [NSManagedObjectID] else { fatalError("[CacheController] Type assertion failed.") }
                let deletedObjects: [AnyHashable: Any] = [NSDeletedObjectsKey: deleteResult]
                NSManagedObjectContext.mergeChanges(fromRemoteContextSave: deletedObjects, into: [container.viewContext])
            }
        } catch {
            print("[CacheController] Failed to purge cache: \(error.localizedDescription)")
        }
    }
}
