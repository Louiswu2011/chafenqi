//
//  TeamSongPickerItem.swift
//  chafenqi
//
//  One song of the course song picker, built from the local chunithm / maimai song lists.
//

import Foundation

/// What the song picker shows; derived from the catalog size and its load progress.
enum TeamSongCatalogState: Equatable {
    case loading, ready, empty, failed

    static func derive(itemCount: Int, isLoading: Bool, failed: Bool) -> TeamSongCatalogState {
        if itemCount > 0 { return .ready }
        if isLoading { return .loading }
        return failed ? .failed : .empty
    }
}

struct TeamSongPickerItem: Identifiable {
    let musicId: Int
    let title: String
    let artist: String
    let coverURL: URL?
    let options: [SongDifficultyOption]

    var id: Int { musicId }

    /// Blank query keeps everything; otherwise matches title or artist, ignoring case.
    static func filter(_ items: [TeamSongPickerItem], query: String) -> [TeamSongPickerItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return items }
        return items.filter {
            $0.title.localizedCaseInsensitiveContains(trimmed) || $0.artist.localizedCaseInsensitiveContains(trimmed)
        }
    }

    /// Songs of the current game; `mode` 0 = chunithm, 1 = maimai.
    @MainActor
    static func items(user: CFQNUser) -> [TeamSongPickerItem] {
        if user.currentMode == 0 {
            return user.data.chunithm.musics.map {
                TeamSongPickerItem(
                    musicId: $0.musicID, title: $0.title, artist: $0.artist, coverURL: $0.coverURL,
                    options: SongDifficultyOption.chunithmOptions(for: $0))
            }
        }
        return user.data.maimai.songlist.map {
            TeamSongPickerItem(
                musicId: $0.musicId, title: $0.title, artist: $0.basicInfo.artist, coverURL: $0.coverURL,
                options: SongDifficultyOption.maimaiOptions(for: $0))
        }
    }
}
