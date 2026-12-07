//
//  SongListFilter.swift
//  chafenqi
//
//  Pure filtering and sorting engine for the song list.
//

import Foundation

/// Pure filtering/sorting for the song list. Build a context once, then call per keystroke or option change.
enum SongListFilter {
    struct ChunithmContext {
        var favIds: Set<String>
        var playedIds: Set<Int>
        var bestScores: [Int: [Int: SongListBestSummary]]

        init(
            favList: String,
            playedIds: [Int],
            bestScores: [Int: [Int: SongListBestSummary]] = [:]
        ) {
            self.favIds = SongListLogic.buildFavSet(favList: favList)
            self.playedIds = Set(playedIds)
            self.bestScores = bestScores
        }
    }

    struct MaimaiContext {
        var favIds: Set<String>
        var playedIds: Set<Int>
        var versionIndexes: Set<Int>
        var genreNames: Set<String>
        var genreTitlesByRaw: [String: String]
        var bestScores: [Int: [Int: SongListBestSummary]]

        init(
            option: SongListFilterOptions,
            favList: String,
            playedIds: [Int],
            versionList: [MaimaiVersionData],
            genreList: [MaimaiGenreData],
            bestScores: [Int: [Int: SongListBestSummary]] = [:]
        ) {
            self.favIds = SongListLogic.buildFavSet(favList: favList)
            self.playedIds = Set(playedIds)
            self.versionIndexes = Set(option.versionSelection.map { selection in
                (versionList.first { $0.title == selection }?.version ?? 0) / 100
            })
            self.genreNames = Set(option.genreSelection.map { selection in
                genreList.first { $0.title == selection }?.genre ?? ""
            })
            self.genreTitlesByRaw = Dictionary(
                genreList.map { ($0.genre, $0.title) },
                uniquingKeysWith: { first, _ in first }
            )
            self.bestScores = bestScores
        }
    }

    static func chunithm(
        songs: [ChunithmMusicData],
        option: SongListFilterOptions,
        searchText: String,
        context: ChunithmContext,
        shuffle: ([ChunithmMusicData]) -> [ChunithmMusicData] = { $0.shuffled() }
    ) -> [ChunithmMusicData] {
        var filteredList = songs
        if option.onlyShowLoved {
            filteredList = filteredList.filter { context.favIds.contains(String($0.musicID)) }
        }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !query.isEmpty {
            filteredList = filteredList.filter {
                $0.title.localizedCaseInsensitiveContains(query) ||
                $0.artist.localizedCaseInsensitiveContains(query) ||
                $0.genre.localizedCaseInsensitiveContains(query)
            }
        }
        if option.hideNotPlayed {
            filteredList = filteredList.filter { context.playedIds.contains($0.musicID) }
        }
        if option.hideWorldsEnd {
            filteredList = filteredList.filter { !isWorldsEnd($0) }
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

        guard option.sortEnabled else { return filteredList }
        if option.sortOrientation == .random {
            return shuffle(filteredList)
        }

        let isDescending = option.sortOrientation == .descent
        let diff = min(max(option.sortDifficulty, 0), 4)

        switch option.sortBy {
        case .level:
            return filteredList.sorted { a, b in
                compareWithSpecialLast(
                    isSpecialA: isWorldsEnd(a),
                    isSpecialB: isWorldsEnd(b)
                ) {
                    compareNumeric(
                        a.charts.enumerated[diff].numericLevel,
                        b.charts.enumerated[diff].numericLevel,
                        descending: isDescending
                    )
                }
            }
        case .constant:
            return filteredList.sorted { a, b in
                compareWithSpecialLast(
                    isSpecialA: isWorldsEnd(a),
                    isSpecialB: isWorldsEnd(b)
                ) {
                    compareNumeric(
                        a.charts.enumerated[diff].constant,
                        b.charts.enumerated[diff].constant,
                        descending: isDescending
                    )
                }
            }
        case .score:
            return filteredList.sorted { a, b in
                compareWithSpecialLast(
                    isSpecialA: isWorldsEnd(a),
                    isSpecialB: isWorldsEnd(b)
                ) {
                    compareOptionalScore(
                        context.bestScores[a.musicID]?[diff]?.numericScore,
                        context.bestScores[b.musicID]?[diff]?.numericScore,
                        descending: isDescending
                    )
                }
            }
        case .bpm:
            return filteredList.sorted { a, b in
                compareNumeric(a.bpm, b.bpm, descending: isDescending)
            }
        }
    }

    static func maimai(
        songs: [MaimaiSongData],
        option: SongListFilterOptions,
        searchText: String,
        context: MaimaiContext,
        shuffle: ([MaimaiSongData]) -> [MaimaiSongData] = { $0.shuffled() }
    ) -> [MaimaiSongData] {
        var filteredList = songs
        if option.onlyShowLoved {
            filteredList = filteredList.filter { context.favIds.contains(String($0.musicId)) }
        }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !query.isEmpty {
            filteredList = filteredList.filter {
                $0.title.localizedCaseInsensitiveContains(query) ||
                $0.basicInfo.artist.localizedCaseInsensitiveContains(query) ||
                $0.basicInfo.genre.localizedCaseInsensitiveContains(query) ||
                (context.genreTitlesByRaw[$0.basicInfo.genre]?.localizedCaseInsensitiveContains(query) ?? false)
            }
        }
        if option.hideNotPlayed {
            filteredList = filteredList.filter { context.playedIds.contains($0.musicId) }
        }
        if option.hideUtage {
            filteredList = filteredList.filter { !isUtage($0) }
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

        guard option.sortEnabled else { return filteredList }
        if option.sortOrientation == .random {
            return shuffle(filteredList)
        }

        let isDescending = option.sortOrientation == .descent
        let diff = min(max(option.sortDifficulty, 0), 4)

        switch option.sortBy {
        case .level:
            return filteredList.sorted { a, b in
                compareWithSpecialLast(
                    isSpecialA: isUtage(a),
                    isSpecialB: isUtage(b)
                ) {
                    compareNumeric(
                        a.getNumericLevelByLevelIndex(diff),
                        b.getNumericLevelByLevelIndex(diff),
                        descending: isDescending
                    )
                }
            }
        case .constant:
            return filteredList.sorted { a, b in
                compareWithSpecialLast(
                    isSpecialA: isUtage(a),
                    isSpecialB: isUtage(b)
                ) {
                    compareNumeric(
                        a.constants.getOrNull(diff),
                        b.constants.getOrNull(diff),
                        descending: isDescending
                    )
                }
            }
        case .score:
            return filteredList.sorted { a, b in
                compareWithSpecialLast(
                    isSpecialA: isUtage(a),
                    isSpecialB: isUtage(b)
                ) {
                    compareOptionalScore(
                        context.bestScores[a.musicId]?[diff]?.numericScore,
                        context.bestScores[b.musicId]?[diff]?.numericScore,
                        descending: isDescending
                    )
                }
            }
        case .bpm:
            return filteredList.sorted { a, b in
                compareNumeric(a.basicInfo.bpm, b.basicInfo.bpm, descending: isDescending)
            }
        }
    }

    /// Titles that appear more than once in the song list (used to mark DX duplicates).
    static func duplicateTitles(in songs: [MaimaiSongData]) -> Set<String> {
        var seen = Set<String>()
        var dup = Set<String>()
        for s in songs where !seen.insert(s.title).inserted { dup.insert(s.title) }
        return dup
    }

    // MARK: - Strict Weak Ordering Helpers

    private static func isUtage(_ song: MaimaiSongData) -> Bool {
        song.basicInfo.genre == "宴会場"
    }

    private static func isWorldsEnd(_ song: ChunithmMusicData) -> Bool {
        song.musicID >= 8000 || song.charts.worldsend.enabled
    }

    private static func compareWithSpecialLast(
        isSpecialA: Bool,
        isSpecialB: Bool,
        body: () -> Bool
    ) -> Bool {
        if isSpecialA != isSpecialB {
            return !isSpecialA
        }
        if isSpecialA && isSpecialB {
            return false
        }
        return body()
    }

    private static func compareNumeric<T: Comparable>(_ a: T, _ b: T, descending: Bool) -> Bool {
        descending ? a > b : a < b
    }

    private static func compareOptionalScore(_ a: Double?, _ b: Double?, descending: Bool) -> Bool {
        switch (a, b) {
        case let (scoreA?, scoreB?):
            return descending ? scoreA > scoreB : scoreA < scoreB
        case (_?, nil):
            return true
        case (nil, _?):
            return false
        case (nil, nil):
            return false
        }
    }
}
