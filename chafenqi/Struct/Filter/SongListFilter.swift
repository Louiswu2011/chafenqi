//
//  SongListFilter.swift
//  chafenqi
//

import Foundation

/// Pure filtering/sorting for the song list. Build a context once, then call per keystroke.
enum SongListFilter {
    struct ChunithmContext {
        var favIds: Set<String>
        var playedIds: Set<Int>

        init(favList: String, playedIds: [Int]) {
            self.favIds = Set(favList.components(separatedBy: ","))
            self.playedIds = Set(playedIds)
        }
    }

    struct MaimaiContext {
        var favIds: Set<String>
        var playedIds: Set<Int>
        var versionIndexes: Set<Int>
        var genreNames: Set<String>

        init(option: SongListFilterOptions, favList: String, playedIds: [Int],
             versionList: [MaimaiVersionData], genreList: [MaimaiGenreData]) {
            self.favIds = Set(favList.components(separatedBy: ","))
            self.playedIds = Set(playedIds)
            self.versionIndexes = Set(option.versionSelection.map { selection in
                (versionList.first { $0.title == selection }?.version ?? 0) / 100
            })
            self.genreNames = Set(option.genreSelection.map { selection in
                genreList.first { $0.title == selection }?.genre ?? ""
            })
        }
    }

    static func chunithm(songs: [ChunithmMusicData], option: SongListFilterOptions,
                         searchText: String, context: ChunithmContext) -> [ChunithmMusicData] {
        var filteredList = songs
        if option.onlyShowLoved {
            filteredList = filteredList.filter { context.favIds.contains(String($0.musicID)) }
        }
        if !searchText.isEmpty {
            filteredList = filteredList.filterTitleAndArtist(keyword: searchText)
        }
        if option.hideNotPlayed {
            filteredList = filteredList.filter { context.playedIds.contains($0.musicID) }
        }
        if option.hideWorldsEnd {
            filteredList = filteredList.filter { $0.musicID < 8000 }
        }
        if !option.levelSelection.isEmpty {
            let levels = Set(option.levelSelection)
            filteredList = filteredList.filter { entry in entry.charts.levels.contains { levels.contains($0) } }
        }
        if !option.versionSelection.isEmpty {
            let versions = Set(option.versionSelection)
            filteredList = filteredList.filter { versions.contains($0.from) }
        }
        if !option.genreSelection.isEmpty {
            let genres = Set(option.genreSelection)
            filteredList = filteredList.filter { genres.contains($0.genre) }
        }

        if !option.sortEnabled { return filteredList }
        switch option.sortBy {
        case .level:
            filteredList = filteredList.sorted { a, b in
                if option.sortOrientation == .descent {
                    return a.charts.enumerated[option.sortDifficulty].numericLevel > b.charts.enumerated[option.sortDifficulty].numericLevel
                } else {
                    return a.charts.enumerated[option.sortDifficulty].numericLevel < b.charts.enumerated[option.sortDifficulty].numericLevel
                }
            }
        case .constant:
            filteredList = filteredList.sorted { a, b in
                if option.sortOrientation == .descent {
                    return a.charts.enumerated[option.sortDifficulty].constant > b.charts.enumerated[option.sortDifficulty].constant
                } else {
                    return a.charts.enumerated[option.sortDifficulty].constant < b.charts.enumerated[option.sortDifficulty].constant
                }
            }
        case .bpm:
            filteredList = filteredList.sorted { a, b in
                if option.sortOrientation == .descent {
                    return a.bpm > b.bpm
                } else {
                    return a.bpm < b.bpm
                }
            }
        }
        return filteredList
    }

    static func maimai(songs: [MaimaiSongData], option: SongListFilterOptions,
                       searchText: String, context: MaimaiContext) -> [MaimaiSongData] {
        var filteredList = songs
        if option.onlyShowLoved {
            filteredList = filteredList.filter { context.favIds.contains(String($0.musicId)) }
        }
        if !searchText.isEmpty {
            filteredList = filteredList.filterTitleAndArtist(keyword: searchText)
        }
        if option.hideNotPlayed {
            filteredList = filteredList.filter { context.playedIds.contains($0.musicId) }
        }
        if option.hideUtage {
            filteredList = filteredList.filter { $0.basicInfo.genre != "宴会場" }
        }
        if !option.levelSelection.isEmpty {
            let levels = Set(option.levelSelection)
            filteredList = filteredList.filter { entry in entry.level.contains { levels.contains($0) } }
        }
        if !option.versionSelection.isEmpty {
            filteredList = filteredList.filter { context.versionIndexes.contains($0.basicInfo.version / 100) }
        }
        if !option.genreSelection.isEmpty {
            filteredList = filteredList.filter { context.genreNames.contains($0.basicInfo.genre) }
        }

        if !option.sortEnabled { return filteredList }
        // NOTE: comparators below intentionally keep the existing behavior (including the a-vs-a typos), see docs L10.
        switch option.sortBy {
        case .level:
            filteredList = filteredList.sorted { a, b in
                if a.basicInfo.genre == "宴会場" || b.basicInfo.genre == "宴会場" { return false }
                if option.sortOrientation == .descent {
                    return a.getNumericLevelByLevelIndex(option.sortDifficulty) > a.getNumericLevelByLevelIndex(option.sortDifficulty)
                } else {
                    return a.getNumericLevelByLevelIndex(option.sortDifficulty) < b.getNumericLevelByLevelIndex(option.sortDifficulty)
                }
            }
        case .constant:
            filteredList = filteredList.sorted { a, b in
                if a.basicInfo.genre == "宴会場" || b.basicInfo.genre == "宴会場" { return false }
                if option.sortOrientation == .descent {
                    return a.constants.getOrNull(option.sortDifficulty) > a.constants.getOrNull(option.sortDifficulty)
                } else {
                    return a.constants.getOrNull(option.sortDifficulty) < a.constants.getOrNull(option.sortDifficulty)
                }
            }
        case .bpm:
            filteredList = filteredList.sorted { a, b in
                if option.sortOrientation == .descent {
                    return a.basicInfo.bpm > b.basicInfo.bpm
                } else {
                    return a.basicInfo.bpm < b.basicInfo.bpm
                }
            }
        }
        return filteredList
    }

    /// Titles that appear more than once in the song list (used to mark DX duplicates).
    static func duplicateTitles(in songs: [MaimaiSongData]) -> Set<String> {
        var seen = Set<String>()
        var dup = Set<String>()
        for s in songs where !seen.insert(s.title).inserted { dup.insert(s.title) }
        return dup
    }
}
