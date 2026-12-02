//
//  UserInfoFetcher.swift
//  chafenqi
//
//  Created by xinyue on 2023/6/28.
//

import Foundation
import UIKit
import CoreData

/// Everything the widget shows, copied out of the store in one read.
struct WidgetSnapshot {
    var isPremium = false
    var maimai: UserMaimaiPlayerInfoEntry?
    var chunithm: UserChunithmPlayerInfo?
    var maiRecentOne: UserMaimaiRecentScoreEntry?
    var chuRecentOne: UserChunithmRecentScoreEntry?

    var maiCover = Data()
    var chuCover = Data()
    var maiBg = Data()
    var chuBg = Data()
    var maiChar = Data()
    var chuChar = Data()

    var custom: WidgetData.Customization?

    static let empty = WidgetSnapshot()
}

struct UserInfoFetcher {
    private struct RawRow {
        var isPremium = false
        var maimai: Data?
        var chunithm: Data?
        var maiRecentOne: Data?
        var chuRecentOne: Data?
        var custom: Data?
        var maiCover: Data?
        var chuCover: Data?
        var maiBg: Data?
        var chuBg: Data?
        var maiChar: Data?
        var chuChar: Data?
    }

    /// Reads the current user's row into a value. Holds no state between calls, so a logout or account switch
    /// can never leave the previous user's data behind.
    static func loadSnapshot(
        defaults: UserDefaults? = UserDefaults(suiteName: "group.com.nltv.chafenqi.shared"),
        controller: WidgetDataController = .shared
    ) -> WidgetSnapshot {
        guard let currentUser = defaults?.string(forKey: "currentUser"), !currentUser.isEmpty else {
            return .empty
        }
        NSLog("[CFQWidget] Current user: " + currentUser)

        let context = controller.container.newBackgroundContext()
        var raw: RawRow?
        context.performAndWait {
            let request = WidgetUser.fetchRequest()
            request.predicate = NSPredicate(format: "username == %@", currentUser)
            request.fetchLimit = 1
            guard let row = (try? context.fetch(request))?.first else { return }
            // Copy every attribute while still on the context's queue.
            raw = RawRow(
                isPremium: row.isPremium, maimai: row.maimai, chunithm: row.chunithm,
                maiRecentOne: row.maiRecentOne, chuRecentOne: row.chuRecentOne, custom: row.custom,
                maiCover: row.maiCover, chuCover: row.chuCover, maiBg: row.maiBg, chuBg: row.chuBg,
                maiChar: row.maiChar, chuChar: row.chuChar)
        }
        guard let raw else { return .empty }

        let decoder = JSONDecoder()
        var snapshot = WidgetSnapshot()
        snapshot.isPremium = raw.isPremium
        snapshot.maimai = raw.maimai.flatMap { try? decoder.decode(UserMaimaiPlayerInfoEntry.self, from: $0) }
        snapshot.chunithm = raw.chunithm.flatMap { try? decoder.decode(UserChunithmPlayerInfo.self, from: $0) }
        snapshot.maiRecentOne = raw.maiRecentOne.flatMap { try? decoder.decode(UserMaimaiRecentScoreEntry.self, from: $0) }
        snapshot.chuRecentOne = raw.chuRecentOne.flatMap { try? decoder.decode(UserChunithmRecentScoreEntry.self, from: $0) }
        if raw.isPremium {
            snapshot.custom = raw.custom.flatMap { try? decoder.decode(WidgetData.Customization.self, from: $0) }
        }
        snapshot.maiCover = raw.maiCover ?? Data()
        snapshot.chuCover = raw.chuCover ?? Data()
        snapshot.maiBg = raw.maiBg ?? Data()
        snapshot.chuBg = raw.chuBg ?? Data()
        snapshot.maiChar = raw.maiChar ?? Data()
        snapshot.chuChar = raw.chuChar ?? Data()
        return snapshot
    }
}
