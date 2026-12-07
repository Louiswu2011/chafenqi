//
//  CFQPersistentData+UpdateTime.swift
//  chafenqi
//

import Foundation

extension CFQPersistentData {
    nonisolated static let songListUpdatedAtKey = "songListUpdatedAt"

    /// Called after the song catalog has been written to disk successfully.
    nonisolated static func recordSongListUpdate(defaults: UserDefaults, now: Date = Date()) {
        defaults.set(now.timeIntervalSince1970, forKey: songListUpdatedAtKey)
    }

    /// Prefers the recorded time, falls back to the catalog file's modification date.
    nonisolated static func songListUpdatedAt(defaults: UserDefaults, file: URL) -> Date? {
        let stored = defaults.double(forKey: songListUpdatedAtKey)
        if stored > 0 { return Date(timeIntervalSince1970: stored) }
        let values = try? file.resourceValues(forKeys: [.contentModificationDateKey])
        return values?.contentModificationDate
    }
}
