//
//  SongListFilter.swift
//  chafenqi
//
//  Pure filtering and sorting engine for the song list.
//

import Foundation

/// Pure filtering/sorting for the song list. Build a context once per data version, then call per keystroke or option change.
enum SongListFilter {
    /// Data-derived lookups for chunithm filtering. Independent of the filter options, so it can be cached
    /// until the library, scores or favorites change.
    struct ChunithmContext {
        var favIds: Set<String>
        var playedIds: Set<Int>
        var bestScores: [Int: [Int: SongListBestSummary]]
        var versionOrder: [String: Int]

        init(
            favIds: Set<String>,
            playedIds: Set<Int>,
            bestScores: [Int: [Int: SongListBestSummary]] = [:],
            versionList: [String] = [],
            versionOrder: [String: Int]? = nil
        ) {
            self.favIds = favIds
            self.playedIds = playedIds
            self.bestScores = bestScores
            self.versionOrder = versionOrder ?? Self.buildVersionOrder(from: versionList)
        }

        init(
            favList: String,
            playedIds: [Int],
            bestScores: [Int: [Int: SongListBestSummary]] = [:],
            versionList: [String] = []
        ) {
            self.init(
                favIds: SongListLogic.buildFavSet(favList: favList),
                playedIds: Set(playedIds),
                bestScores: bestScores,
                versionList: versionList
            )
        }

        static func buildVersionOrder(from versionList: [String]) -> [String: Int] {
            Dictionary(
                versionList.enumerated().map { ($1, $0) },
                uniquingKeysWith: { first, _ in first }
            )
        }
    }

    /// Data-derived lookups for maimai filtering. Selected versions/genres are resolved against these
    /// lookups at filter time, so the context does not depend on the filter options.
    struct MaimaiContext {
        var favIds: Set<String>
        var playedIds: Set<Int>
        var versionIndexByTitle: [String: Int]
        var genreRawByTitle: [String: String]
        var genreTitlesByRaw: [String: String]
        var bestScores: [Int: [Int: SongListBestSummary]]

        init(
            favIds: Set<String>,
            playedIds: Set<Int>,
            versionList: [MaimaiVersionData],
            genreList: [MaimaiGenreData],
            bestScores: [Int: [Int: SongListBestSummary]] = [:]
        ) {
            self.favIds = favIds
            self.playedIds = playedIds
            self.versionIndexByTitle = Dictionary(
                versionList.map { ($0.title, $0.version / 100) },
                uniquingKeysWith: { first, _ in first }
            )
            self.genreRawByTitle = Dictionary(
                genreList.map { ($0.title, $0.genre) },
                uniquingKeysWith: { first, _ in first }
            )
            self.genreTitlesByRaw = Dictionary(
                genreList.map { ($0.genre, $0.title) },
                uniquingKeysWith: { first, _ in first }
            )
            self.bestScores = bestScores
        }

        init(
            favList: String,
            playedIds: [Int],
            versionList: [MaimaiVersionData],
            genreList: [MaimaiGenreData],
            bestScores: [Int: [Int: SongListBestSummary]] = [:]
        ) {
            self.init(
                favIds: SongListLogic.buildFavSet(favList: favList),
                playedIds: Set(playedIds),
                versionList: versionList,
                genreList: genreList,
                bestScores: bestScores
            )
        }
    }

    // MARK: - Chart Existence

    /// Whether the maimai song has a valid chart at `levelIndex` (so "no such chart" is distinguishable from "not played").
    static func maimaiChartExists(_ song: MaimaiSongData, levelIndex: Int) -> Bool {
        if let level = song.level[orNil: levelIndex] {
            let trimmed = level.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty && trimmed != "0" { return true }
        }
        return false
    }

    /// Whether the chunithm song has an enabled chart at `levelIndex` (Ultima does not exist for every song).
    static func chunithmChartExists(_ song: ChunithmMusicData, levelIndex: Int) -> Bool {
        chunithmChart(song, levelIndex: levelIndex)?.enabled ?? false
    }

    private static func chunithmChart(_ song: ChunithmMusicData, levelIndex: Int) -> ChunithmMusicData.Charts.Chart? {
        switch levelIndex {
        case 0: return song.charts.basic
        case 1: return song.charts.advanced
        case 2: return song.charts.expert
        case 3: return song.charts.master
        case 4: return song.charts.ultima
        default: return nil
        }
    }

    // MARK: - Public Entry Points

    static func chunithm(
        songs: [ChunithmMusicData],
        option: SongListFilterOptions,
        searchText: String,
        context: ChunithmContext,
        shuffleSeed: UInt64 = 0,
        shuffle: (([ChunithmMusicData]) -> [ChunithmMusicData])? = nil
    ) -> [ChunithmMusicData] {
        let isIncluded = chunithmPredicate(option: option, searchText: searchText, context: context)
        let filteredList = songs.filter(isIncluded)

        guard option.sortEnabled else { return filteredList }
        if option.sortOrientation == .random {
            if let shuffle { return shuffle(filteredList) }
            return seededShuffle(filteredList, seed: shuffleSeed, id: \.musicID)
        }

        let isDescending = option.sortOrientation == .descent
        let diff = min(max(option.sortDifficulty, 0), 4)

        switch option.sortBy {
        case .level:
            return decorateSort(filteredList, descending: isDescending) { song in
                let group = chunithmGroup(song, diff: diff)
                return (group, group == 0 ? chunithmChart(song, levelIndex: diff)?.numericLevel : nil)
            }
        case .constant:
            return decorateSort(filteredList, descending: isDescending) { song in
                let group = chunithmGroup(song, diff: diff)
                return (group, group == 0 ? chunithmChart(song, levelIndex: diff)?.constant : nil)
            }
        case .score:
            return decorateSort(filteredList, descending: isDescending) { song in
                let group = chunithmGroup(song, diff: diff)
                return (group, group == 0 ? context.bestScores[song.musicID]?[diff]?.numericScore : nil)
            }
        case .bpm:
            return decorateSort(filteredList, descending: isDescending) { song in
                (0, Double(song.bpm))
            }
        case .release:
            let order = context.versionOrder.isEmpty
                ? ChunithmContext.buildVersionOrder(from: songs.map(\.from).filter { !$0.isEmpty }.unique)
                : context.versionOrder
            return decorateSort(filteredList, descending: isDescending) { song in
                guard let versionIndex = order[song.from] else { return (0, nil) }
                let idPart = song.musicID < 8000 ? song.musicID : 0
                return (0, Double(versionIndex) * 100_000 + Double(idPart))
            }
        }
    }

    static func maimai(
        songs: [MaimaiSongData],
        option: SongListFilterOptions,
        searchText: String,
        context: MaimaiContext,
        shuffleSeed: UInt64 = 0,
        shuffle: (([MaimaiSongData]) -> [MaimaiSongData])? = nil
    ) -> [MaimaiSongData] {
        let isIncluded = maimaiPredicate(option: option, searchText: searchText, context: context)
        let filteredList = songs.filter(isIncluded)

        guard option.sortEnabled else { return filteredList }
        if option.sortOrientation == .random {
            if let shuffle { return shuffle(filteredList) }
            return seededShuffle(filteredList, seed: shuffleSeed, id: \.musicId)
        }

        let isDescending = option.sortOrientation == .descent
        let diff = min(max(option.sortDifficulty, 0), 4)

        switch option.sortBy {
        case .level:
            return decorateSort(filteredList, descending: isDescending) { song in
                let group = maimaiGroup(song, diff: diff)
                return (group, group == 0 ? maimaiNumericLevel(song, levelIndex: diff) : nil)
            }
        case .constant:
            return decorateSort(filteredList, descending: isDescending) { song in
                let group = maimaiGroup(song, diff: diff)
                return (group, group == 0 ? song.constants.getOrNull(diff) : nil)
            }
        case .score:
            return decorateSort(filteredList, descending: isDescending) { song in
                let group = maimaiGroup(song, diff: diff)
                return (group, group == 0 ? context.bestScores[song.musicId]?[diff]?.numericScore : nil)
            }
        case .bpm:
            return decorateSort(filteredList, descending: isDescending) { song in
                (0, Double(song.basicInfo.bpm))
            }
        case .release:
            return decorateSort(filteredList, descending: isDescending) { song in
                (0, Double(song.basicInfo.version))
            }
        }
    }

    /// Count-only path used by the filter sheet preview: same predicate as `chunithm(...)`, but no sorting
    /// and no result array.
    static func count(
        songs: [ChunithmMusicData],
        option: SongListFilterOptions,
        searchText: String,
        context: ChunithmContext
    ) -> Int {
        let isIncluded = chunithmPredicate(option: option, searchText: searchText, context: context)
        var total = 0
        for song in songs where isIncluded(song) { total += 1 }
        return total
    }

    static func count(
        songs: [MaimaiSongData],
        option: SongListFilterOptions,
        searchText: String,
        context: MaimaiContext
    ) -> Int {
        let isIncluded = maimaiPredicate(option: option, searchText: searchText, context: context)
        var total = 0
        for song in songs where isIncluded(song) { total += 1 }
        return total
    }

    /// Options with the sort-only fields reset. Two options that normalize equally always have the same match count.
    static func normalizedForCounting(_ option: SongListFilterOptions) -> SongListFilterOptions {
        var normalized = option
        let defaults = SongListFilterOptions()
        normalized.sortEnabled = defaults.sortEnabled
        normalized.sortOrientation = defaults.sortOrientation
        normalized.sortBy = defaults.sortBy
        normalized.sortDifficulty = defaults.sortDifficulty
        return normalized
    }

    /// Titles that appear more than once in the song list (used to mark DX duplicates).
    static func duplicateTitles(in songs: [MaimaiSongData]) -> Set<String> {
        var seen = Set<String>()
        var dup = Set<String>()
        for s in songs where !seen.insert(s.title).inserted { dup.insert(s.title) }
        return dup
    }

    // MARK: - Predicates

    private static func chunithmPredicate(
        option: SongListFilterOptions,
        searchText: String,
        context: ChunithmContext
    ) -> (ChunithmMusicData) -> Bool {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let levels = Set(option.levelSelection)
        let versions = Set(option.versionSelection)
        let genres = Set(option.genreSelection)
        return { song in
            if option.onlyShowLoved, !context.favIds.contains(String(song.musicID)) { return false }
            if !query.isEmpty,
               !(song.title.localizedCaseInsensitiveContains(query)
                 || song.artist.localizedCaseInsensitiveContains(query)
                 || song.genre.localizedCaseInsensitiveContains(query)) {
                return false
            }
            if option.hideNotPlayed, !context.playedIds.contains(song.musicID) { return false }
            if option.hideWorldsEnd, isWorldsEnd(song) { return false }
            if !levels.isEmpty, !song.charts.levels.contains(where: { levels.contains($0) }) { return false }
            if !versions.isEmpty, !versions.contains(song.from) { return false }
            if !genres.isEmpty, !genres.contains(song.genre) { return false }
            return true
        }
    }

    private static func maimaiPredicate(
        option: SongListFilterOptions,
        searchText: String,
        context: MaimaiContext
    ) -> (MaimaiSongData) -> Bool {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let levels = Set(option.levelSelection)
        let versionIndexes = Set(option.versionSelection.map { context.versionIndexByTitle[$0] ?? 0 })
        let genreNames = Set(option.genreSelection.map { context.genreRawByTitle[$0] ?? "" })
        let hasVersions = !option.versionSelection.isEmpty
        let hasGenres = !option.genreSelection.isEmpty
        return { song in
            if option.onlyShowLoved, !context.favIds.contains(String(song.musicId)) { return false }
            if !query.isEmpty,
               !(song.title.localizedCaseInsensitiveContains(query)
                 || song.basicInfo.artist.localizedCaseInsensitiveContains(query)
                 || song.basicInfo.genre.localizedCaseInsensitiveContains(query)
                 || (context.genreTitlesByRaw[song.basicInfo.genre]?.localizedCaseInsensitiveContains(query) ?? false)) {
                return false
            }
            if option.hideNotPlayed, !context.playedIds.contains(song.musicId) { return false }
            if option.hideUtage, isUtage(song) { return false }
            if !levels.isEmpty, !song.level.contains(where: { levels.contains($0) }) { return false }
            if hasVersions, !versionIndexes.contains(song.basicInfo.version / 100) { return false }
            if hasGenres, !genreNames.contains(song.basicInfo.genre) { return false }
            return true
        }
    }

    // MARK: - Sorting

    /// Group 0: sortable normal chart, 1: target chart does not exist, 2: special chart (Utage / World's End).
    private static func chunithmGroup(_ song: ChunithmMusicData, diff: Int) -> Int {
        if isWorldsEnd(song) { return 2 }
        return chunithmChartExists(song, levelIndex: diff) ? 0 : 1
    }

    private static func maimaiGroup(_ song: MaimaiSongData, diff: Int) -> Int {
        if isUtage(song) { return 2 }
        return maimaiChartExists(song, levelIndex: diff) ? 0 : 1
    }

    private static func maimaiNumericLevel(_ song: MaimaiSongData, levelIndex: Int) -> Double? {
        guard let level = song.level[orNil: levelIndex] else { return nil }
        var numeric = Double(level.replacingOccurrences(of: "+", with: "")) ?? 0.0
        if level.contains("+") { numeric += 0.5 }
        return numeric
    }

    private struct SortRow {
        let index: Int
        let group: Int
        let key: Double?
    }

    /// Decorate-sort-undecorate: sort keys are computed once per song, then the comparator only touches plain values.
    /// Order: group asc; inside group 0 by key (songs without a key, e.g. unplayed, after keyed ones);
    /// everything else keeps the source order, which also makes the result deterministic.
    private static func decorateSort<Song>(
        _ songs: [Song],
        descending: Bool,
        decorate: (Song) -> (group: Int, key: Double?)
    ) -> [Song] {
        var rows: [SortRow] = []
        rows.reserveCapacity(songs.count)
        for (index, song) in songs.enumerated() {
            let decorated = decorate(song)
            rows.append(SortRow(index: index, group: decorated.group, key: decorated.key))
        }
        rows.sort { a, b in
            if a.group != b.group { return a.group < b.group }
            if a.group == 0 {
                switch (a.key, b.key) {
                case let (ka?, kb?):
                    if ka != kb { return descending ? ka > kb : ka < kb }
                case (_?, nil):
                    return true
                case (nil, _?):
                    return false
                case (nil, nil):
                    break
                }
            }
            return a.index < b.index
        }
        return rows.map { songs[$0.index] }
    }

    // MARK: - Shuffle

    /// Deterministic shuffle: the order depends only on `seed` and each song's id, so repeated
    /// filtering (search, refresh) keeps the same order until the seed changes.
    static func seededShuffle<Song>(_ songs: [Song], seed: UInt64, id: KeyPath<Song, Int>) -> [Song] {
        songs
            .map { (shuffleKey(id: $0[keyPath: id], seed: seed), $0[keyPath: id], $0) }
            .sorted { a, b in a.0 != b.0 ? a.0 < b.0 : a.1 < b.1 }
            .map { $0.2 }
    }

    static func shuffleKey(id: Int, seed: UInt64) -> UInt64 {
        // splitmix64 over (seed + id)
        var z = seed &+ UInt64(bitPattern: Int64(id)) &* 0x9E37_79B9_7F4A_7C15
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    // MARK: - Special Charts

    static func isUtage(_ song: MaimaiSongData) -> Bool {
        song.basicInfo.genre == "宴会場"
    }

    static func isWorldsEnd(_ song: ChunithmMusicData) -> Bool {
        song.musicID >= 8000 || song.charts.worldsend.enabled
    }
}
