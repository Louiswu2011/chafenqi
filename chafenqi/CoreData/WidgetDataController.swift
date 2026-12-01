//
//  WidgetDataController.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/6/30.
//

import Foundation
import CoreData

class WidgetDataController {
    static let shared = WidgetDataController()
    
    /// Loaded only once: a second `NSPersistentContainer(name:)` would declare `WidgetUser` again.
    static let managedObjectModel: NSManagedObjectModel = {
        let bundle = Bundle(for: WidgetDataController.self)
        guard let url = bundle.url(forResource: "WidgetData", withExtension: "momd"),
              let model = NSManagedObjectModel(contentsOf: url)
        else {
            fatalError("[WidgetDataController] Failed to load WidgetData model")
        }
        return model
    }()
    
    let encoder = JSONEncoder()
    
    let container: NSPersistentContainer
    
    /// - Parameter storeURL: location of the sqlite store; `nil` uses the App Group container.
    init(storeURL: URL? = nil) {
        print("[WidgetDataController] Initializing persistent stores...")
        container = NSPersistentContainer(name: "WidgetData", managedObjectModel: Self.managedObjectModel)
        let resolvedURL = storeURL ?? FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: "group.com.nltv.chafenqi.shared")?
            .appendingPathComponent("WidgetData.sqlite")
        if let resolvedURL {
            let description = NSPersistentStoreDescription(url: resolvedURL)
            description.shouldMigrateStoreAutomatically = true
            description.shouldInferMappingModelAutomatically = true
            container.persistentStoreDescriptions = [description]
        }
        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        container.loadPersistentStores { (storeDescription, error) in
            if let error = error as NSError? {
                fatalError("[CacheController] Container load failed: \(error)")
            }
            print("[WidgetDataController] Loaded store: \(storeDescription.description)")
        }
    }
    
    func save(data: WidgetData) throws {
        let backgroundContext = container.newBackgroundContext()
        backgroundContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        try backgroundContext.performAndWait {
            let request = WidgetUser.fetchRequest()
            request.predicate = NSPredicate(format: "username == %@", data.username)
            request.fetchLimit = 1
            let widgetData = try backgroundContext.fetch(request).first ?? WidgetUser(context: backgroundContext)
            widgetData.username = data.username
            widgetData.isPremium = data.isPremium
            widgetData.maimai = nil
            widgetData.chunithm = nil
            widgetData.chuRecentOne = nil
            widgetData.maiRecentOne = nil
            widgetData.chuChar = nil
            widgetData.chuBg = nil
            widgetData.maiChar = nil
            widgetData.maiBg = nil
            widgetData.custom = nil
            if let data = data.maimaiInfo {
                widgetData.maimai = try encoder.encode(data)
            }
            if let data = data.chunithmInfo {
                widgetData.chunithm = try encoder.encode(data)
            }
            if let data = data.maiRecentOne {
                widgetData.maiRecentOne = try encoder.encode(data)
            }
            if let data = data.chuRecentOne {
                widgetData.chuRecentOne = try encoder.encode(data)
            }
            if let data = data.custom {
                widgetData.custom = try encoder.encode(data)
            }
            widgetData.maiCover = data.maiCover
            widgetData.chuCover = data.chuCover
            widgetData.maiBg = data.maiBg
            widgetData.chuBg = data.chuBg
            widgetData.maiChar = data.maiChar
            widgetData.chuChar = data.chuChar
            
            if backgroundContext.hasChanges {
                print("[WidgetDataController] Saving widget data of", widgetData.username ?? "unknown user")
                try backgroundContext.save()
            }
        }
    }
}
