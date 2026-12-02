//
//  SongListFilterTests.swift
//  chafenqiTests
//

import XCTest
@testable import chafenqi

final class SongListFilterTests: XCTestCase {
    // MARK: fixtures

    private func chart(_ level: String, _ constant: Double) -> ChunithmMusicData.Charts.Chart {
        .init(enabled: true, constant: constant, level: level, charter: nil)
    }

    private func chu(_ id: Int, _ title: String, artist: String = "A", genre: String = "G1", bpm: Int = 100,
                     from: String = "v1", levels: [String] = ["1", "2", "7", "11+", "14"]) -> ChunithmMusicData {
        let c = levels.enumerated().map { chart($0.element, Double($0.element.replacingOccurrences(of: "+", with: "")) ?? 0 + ($0.element.contains("+") ? 0.6 : 0.0)) }
        return ChunithmMusicData(
            musicID: id, title: title, artist: artist, genre: genre, bpm: bpm, from: from,
            charts: .init(basic: c[0], advanced: c[1], expert: c[2], master: c[3], ultima: c[4],
                          worldsend: .init(enabled: id >= 8000, constant: 0, level: "", charter: nil, wetype: "", wediff: 3)))
    }

    private func mai(_ id: Int, _ title: String, type: String = "SD", artist: String = "A", genre: String = "g1",
                     bpm: Int = 120, version: Int = 10000, level: [String] = ["2", "5", "8", "11", "13+"],
                     constants: [Double] = [2.0, 5.0, 8.0, 11.0, 13.7]) -> MaimaiSongData {
        MaimaiSongData(
            musicId: id, title: title, type: type, constants: constants, level: level, charts: [], coverId: id,
            basicInfo: .init(title: title, artist: artist, genre: genre, bpm: bpm, version: version, isNew: false))
    }

    private var chuSongs: [ChunithmMusicData] {
        [
            chu(1, "Alpha", artist: "Foo", genre: "G1", bpm: 150, from: "v1", levels: ["1", "2", "7", "11+", "14"]),
            chu(2, "Beta", artist: "Bar", genre: "G2", bpm: 180, from: "v2", levels: ["1", "3", "8", "12", "14+"]),
            chu(3, "gamma", artist: "FOO", genre: "G1", bpm: 90, from: "v2", levels: ["2", "4", "9", "13", "15"]),
            chu(4, "Delta", artist: "Baz", genre: "G3", bpm: 200, from: "v3", levels: ["1", "2", "7", "11", "13+"]),
            chu(8001, "WE One", artist: "Foo", genre: "G2", bpm: 120, from: "v3", levels: ["", "", "", "", ""]),
            chu(5, "Epsilon", artist: "Qux", genre: "G1", bpm: 130, from: "v1", levels: ["1", "2", "7", "12", "14"]),
        ]
    }

    private var maiSongs: [MaimaiSongData] {
        [
            mai(1, "Alpha", genre: "g1", bpm: 150, version: 10000, level: ["2", "5", "8", "11", "13+"]),
            mai(10001, "Alpha", type: "DX", genre: "g1", bpm: 150, version: 15000, level: ["2", "6", "9", "12", "14"]),
            mai(2, "Beta", artist: "Bar", genre: "g2", bpm: 180, version: 11000, level: ["3", "5", "8", "12", "14+"]),
            mai(3, "Utage Song", artist: "Foo", genre: "宴会場", bpm: 100, version: 12000, level: ["15", "", "", "", ""]),
            mai(4, "Gamma", artist: "FOO", genre: "g3", bpm: 90, version: 15100, level: ["2", "4", "9", "13", "15"]),
            mai(5, "Delta", artist: "Baz", genre: "g2", bpm: 200, version: 10100, level: ["1", "2", "7", "11", "13+"]),
        ]
    }

    private let versionList = [
        MaimaiVersionData(id: 0, title: "maimai", version: 10000),
        MaimaiVersionData(id: 1, title: "PLUS", version: 11000),
        MaimaiVersionData(id: 2, title: "DX", version: 15000),
        MaimaiVersionData(id: 3, title: "DXPLUS", version: 15100),
    ]
    private let genreList = [
        MaimaiGenreData(id: 0, title: "G-ONE", genre: "g1"),
        MaimaiGenreData(id: 1, title: "G-TWO", genre: "g2"),
        MaimaiGenreData(id: 2, title: "G-THREE", genre: "g3"),
    ]

    // MARK: reference (old logic copied verbatim from SongListView)

    private func refChunithm(_ all: [ChunithmMusicData], option: SongListFilterOptions, searchText: String,
                             favList: String, playedId: [Int]) -> [ChunithmMusicData] {
        var filteredList = all
        if option.onlyShowLoved {
            filteredList = filteredList.filter { entry in favList.components(separatedBy: ",").contains(String(entry.musicID)) }
        }
        if !searchText.isEmpty {
            filteredList = filteredList.filterTitleAndArtist(keyword: searchText)
        }
        if option.hideNotPlayed {
            filteredList = filteredList.filter { entry in playedId.contains(entry.musicID) }
        }
        if option.hideWorldsEnd {
            filteredList = filteredList.filter { entry in entry.musicID < 8000 }
        }
        if !option.levelSelection.isEmpty {
            filteredList = filteredList.filter { entry in anyCommonElements(lhs: entry.charts.levels, rhs: option.levelSelection) }
        }
        if !option.versionSelection.isEmpty {
            filteredList = filteredList.filter { entry in option.versionSelection.contains(entry.from) }
        }
        if !option.genreSelection.isEmpty {
            filteredList = filteredList.filter { entry in option.genreSelection.contains(entry.genre) }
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

    private func refMaimai(_ all: [MaimaiSongData], option: SongListFilterOptions, searchText: String,
                           favList: String, playedId: [Int]) -> [MaimaiSongData] {
        var filteredList = all
        if option.onlyShowLoved {
            filteredList = filteredList.filter { entry in favList.components(separatedBy: ",").contains(String(entry.musicId)) }
        }
        if !searchText.isEmpty {
            filteredList = filteredList.filterTitleAndArtist(keyword: searchText)
        }
        if option.hideNotPlayed {
            filteredList = filteredList.filter { entry in playedId.contains(entry.musicId) }
        }
        if option.hideUtage {
            filteredList = filteredList.filter { entry in entry.basicInfo.genre != "宴会場" }
        }
        if !option.levelSelection.isEmpty {
            filteredList = filteredList.filter { entry in anyCommonElements(lhs: entry.level, rhs: option.levelSelection) }
        }
        if !option.versionSelection.isEmpty {
            filteredList = filteredList.filter { entry in
                let versionIndexes = option.versionSelection.map { selection in (versionList.first { version in version.title == selection }?.version ?? 0) / 100 }
                return versionIndexes.contains(entry.basicInfo.version / 100)
            }
        }
        if !option.genreSelection.isEmpty {
            filteredList = filteredList.filter { entry in
                let genreOrigNames = option.genreSelection.map { selection in genreList.first { genre in genre.title == selection }?.genre ?? "" }
                return genreOrigNames.contains(entry.basicInfo.genre)
            }
        }

        if !option.sortEnabled { return filteredList }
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

    // MARK: option combinations

    private func options() -> [SongListFilterOptions] {
        var list: [SongListFilterOptions] = []
        func o(_ f: (inout SongListFilterOptions) -> Void) {
            var x = SongListFilterOptions(); f(&x); list.append(x)
        }
        o { _ in }
        o { $0.hideWorldsEnd = false; $0.hideUtage = false }
        o { $0.onlyShowLoved = true }
        o { $0.onlyShowLoved = true; $0.hideWorldsEnd = false; $0.hideUtage = false }
        o { $0.hideNotPlayed = true }
        o { $0.hideNotPlayed = true; $0.onlyShowLoved = true }
        o { $0.levelSelection = ["14", "13+"] }
        o { $0.levelSelection = ["12"]; $0.hideUtage = false }
        o { $0.versionSelection = ["v2"] ; $0.hideWorldsEnd = false }
        o { $0.versionSelection = ["maimai", "DXPLUS"]; $0.hideUtage = false }
        o { $0.versionSelection = ["PLUS"] }
        o { $0.genreSelection = ["G1", "G3"] }
        o { $0.genreSelection = ["G-ONE", "G-THREE"] }
        o { $0.genreSelection = ["G-TWO"]; $0.hideUtage = false }
        o { $0.genreSelection = ["not-exist"] }
        o { $0.versionSelection = ["not-exist"] }
        o { $0.sortEnabled = true; $0.sortBy = .bpm; $0.sortOrientation = .descent }
        o { $0.sortEnabled = true; $0.sortBy = .bpm; $0.sortOrientation = .ascent; $0.hideUtage = false; $0.hideWorldsEnd = false }
        for d in 0..<5 {
            for orient in [CFQSortMethod.ascent, .descent] {
                o { $0.sortEnabled = true; $0.sortBy = .level; $0.sortOrientation = orient; $0.sortDifficulty = d }
                o { $0.sortEnabled = true; $0.sortBy = .constant; $0.sortOrientation = orient; $0.sortDifficulty = d; $0.hideUtage = false }
            }
        }
        o { $0.sortEnabled = true; $0.sortBy = .level; $0.levelSelection = ["14", "13+"]; $0.genreSelection = ["G1", "g1"]; $0.sortDifficulty = 4 }
        return list
    }

    private let favList = "1,3,10001,4,"
    private let playedIds = [1, 10001, 2, 4, 8001, 5]
    private let searches = ["", "foo", "ALPHA", "zzz", "ba"]

    // MARK: tests

    func testChunithmMatchesReference() {
        let ctx = SongListFilter.ChunithmContext(favList: favList, playedIds: playedIds)
        for opt in options() {
            for s in searches {
                let expected = refChunithm(chuSongs, option: opt, searchText: s, favList: favList, playedId: playedIds).map(\.musicID)
                let actual = SongListFilter.chunithm(songs: chuSongs, option: opt, searchText: s, context: ctx).map(\.musicID)
                XCTAssertEqual(actual, expected, "opt=\(opt) search=\(s)")
            }
        }
    }

    func testMaimaiMatchesReference() {
        for opt in options() {
            let ctx = SongListFilter.MaimaiContext(option: opt, favList: favList, playedIds: playedIds,
                                                   versionList: versionList, genreList: genreList)
            for s in searches {
                let expected = refMaimai(maiSongs, option: opt, searchText: s, favList: favList, playedId: playedIds).map(\.musicId)
                let actual = SongListFilter.maimai(songs: maiSongs, option: opt, searchText: s, context: ctx).map(\.musicId)
                XCTAssertEqual(actual, expected, "opt=\(opt) search=\(s)")
            }
        }
    }

    func testLovedFilterNonEmpty() {
        var opt = SongListFilterOptions(); opt.onlyShowLoved = true
        let ctx = SongListFilter.ChunithmContext(favList: "1,3", playedIds: [])
        XCTAssertEqual(SongListFilter.chunithm(songs: chuSongs, option: opt, searchText: "", context: ctx).map(\.musicID), [1, 3])
    }

    func testDuplicateTitles() {
        XCTAssertEqual(SongListFilter.duplicateTitles(in: maiSongs), ["Alpha"])
        XCTAssertEqual(SongListFilter.duplicateTitles(in: []), [])
    }
}
