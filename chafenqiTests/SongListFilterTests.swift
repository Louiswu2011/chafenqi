//
//  SongListFilterTests.swift
//  chafenqiTests
//
//  Created for song list filter & sort testing.
//

import XCTest
@testable import chafenqi

final class SongListFilterTests: XCTestCase {
    // MARK: fixtures

    private func chart(_ level: String, _ constant: Double, enabled: Bool = true) -> ChunithmMusicData.Charts.Chart {
        .init(enabled: enabled, constant: constant, level: level, charter: nil)
    }

    private func chu(
        _ id: Int,
        _ title: String,
        artist: String = "A",
        genre: String = "G1",
        bpm: Int = 100,
        from: String = "v1",
        levels: [String] = ["1", "2", "7", "11+", "14"],
        constants: [Double]? = nil
    ) -> ChunithmMusicData {
        let c = levels.enumerated().map { index, levelStr in
            let fallbackBase = Double(levelStr.replacingOccurrences(of: "+", with: "")) ?? 0.0
            let fallbackVal = fallbackBase + (levelStr.contains("+") ? 0.6 : 0.0)
            let constVal = constants?[orNil: index] ?? fallbackVal
            return chart(levelStr, constVal)
        }
        return ChunithmMusicData(
            musicID: id, title: title, artist: artist, genre: genre, bpm: bpm, from: from,
            charts: .init(basic: c[0], advanced: c[1], expert: c[2], master: c[3], ultima: c[4],
                          worldsend: .init(enabled: id >= 8000, constant: 0, level: "", charter: nil, wetype: "狂", wediff: 3)))
    }

    private func mai(
        _ id: Int,
        _ title: String,
        type: String = "SD",
        artist: String = "A",
        genre: String = "g1",
        bpm: Int = 120,
        version: Int = 10000,
        level: [String] = ["2", "5", "8", "11", "13+"],
        constants: [Double] = [2.0, 5.0, 8.0, 11.0, 13.7]
    ) -> MaimaiSongData {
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
            mai(1, "Alpha", genre: "g1", bpm: 150, version: 10000, level: ["2", "5", "8", "11", "13+"], constants: [2.0, 5.0, 8.0, 11.2, 13.7]),
            mai(10001, "Alpha", type: "DX", genre: "g1", bpm: 150, version: 15000, level: ["2", "6", "9", "12", "14"], constants: [2.5, 6.2, 9.4, 12.1, 14.2]),
            mai(2, "Beta", artist: "Bar", genre: "g2", bpm: 180, version: 11000, level: ["3", "5", "8", "12+", "14+"], constants: [3.1, 5.5, 8.6, 12.7, 14.8]),
            mai(3, "Utage Song", artist: "Foo", genre: "宴会場", bpm: 100, version: 12000, level: ["15", "", "", "", ""], constants: [0.0]),
            mai(4, "Gamma", artist: "FOO", genre: "g3", bpm: 90, version: 15100, level: ["2", "4", "9", "13", "15"], constants: [2.2, 4.1, 9.1, 13.4, 15.0]),
            mai(5, "Delta", artist: "Baz", genre: "g2", bpm: 200, version: 10100, level: ["1", "2", "7", "11+", "13"], constants: [1.0, 2.0, 7.0, 11.8, 13.1]),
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

    // MARK: reference (corrected expected logic)

    private func refChunithm(_ all: [ChunithmMusicData], option: SongListFilterOptions, searchText: String,
                             favList: String, playedId: [Int], bestScores: [Int: [Int: SongListBestSummary]] = [:]) -> [ChunithmMusicData] {
        var filteredList = all
        if option.onlyShowLoved {
            let favSet = SongListLogic.buildFavSet(favList: favList)
            filteredList = filteredList.filter { favSet.contains(String($0.musicID)) }
        }
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            filteredList = filteredList.filter {
                $0.title.localizedCaseInsensitiveContains(trimmed) ||
                $0.artist.localizedCaseInsensitiveContains(trimmed) ||
                $0.genre.localizedCaseInsensitiveContains(trimmed)
            }
        }
        if option.hideNotPlayed {
            filteredList = filteredList.filter { playedId.contains($0.musicID) }
        }
        if option.hideWorldsEnd {
            filteredList = filteredList.filter { $0.musicID < 8000 && !$0.charts.worldsend.enabled }
        }
        if !option.levelSelection.isEmpty {
            filteredList = filteredList.filter { entry in anyCommonElements(lhs: entry.charts.levels, rhs: option.levelSelection) }
        }
        if !option.versionSelection.isEmpty {
            filteredList = filteredList.filter { option.versionSelection.contains($0.from) }
        }
        if !option.genreSelection.isEmpty {
            filteredList = filteredList.filter { option.genreSelection.contains($0.genre) }
        }

        if !option.sortEnabled { return filteredList }
        let isWE: (ChunithmMusicData) -> Bool = { $0.musicID >= 8000 || $0.charts.worldsend.enabled }
        let diff = min(max(option.sortDifficulty, 0), 4)

        switch option.sortBy {
        case .level:
            filteredList = filteredList.sorted { a, b in
                let aWE = isWE(a), bWE = isWE(b)
                if aWE != bWE { return !aWE }
                if aWE && bWE { return false }
                let la = a.charts.enumerated[diff].numericLevel
                let lb = b.charts.enumerated[diff].numericLevel
                return option.sortOrientation == .descent ? la > lb : la < lb
            }
        case .constant:
            filteredList = filteredList.sorted { a, b in
                let aWE = isWE(a), bWE = isWE(b)
                if aWE != bWE { return !aWE }
                if aWE && bWE { return false }
                let ca = a.charts.enumerated[diff].constant
                let cb = b.charts.enumerated[diff].constant
                return option.sortOrientation == .descent ? ca > cb : ca < cb
            }
        case .score:
            filteredList = filteredList.sorted { a, b in
                let aWE = isWE(a), bWE = isWE(b)
                if aWE != bWE { return !aWE }
                if aWE && bWE { return false }
                let sa = bestScores[a.musicID]?[diff]?.numericScore
                let sb = bestScores[b.musicID]?[diff]?.numericScore
                switch (sa, sb) {
                case let (va?, vb?):
                    return option.sortOrientation == .descent ? va > vb : va < vb
                case (_?, nil):
                    return true
                case (nil, _?):
                    return false
                case (nil, nil):
                    return false
                }
            }
        case .bpm:
            filteredList = filteredList.sorted { a, b in
                option.sortOrientation == .descent ? a.bpm > b.bpm : a.bpm < b.bpm
            }
        case .release:
            let versionOrder = Dictionary(
                all.map(\.from).filter { !$0.isEmpty }.unique.enumerated().map { ($1, $0) },
                uniquingKeysWith: { first, _ in first }
            )
            filteredList = filteredList.sorted { a, b in
                guard let va = versionOrder[a.from], let vb = versionOrder[b.from] else {
                    if versionOrder[a.from] != nil { return true }
                    if versionOrder[b.from] != nil { return false }
                    return false
                }
                let ka = Double(va) * 100_000 + Double(a.musicID < 8000 ? a.musicID : 0)
                let kb = Double(vb) * 100_000 + Double(b.musicID < 8000 ? b.musicID : 0)
                if ka == kb { return false }
                return option.sortOrientation == .descent ? ka > kb : ka < kb
            }
        }
        return filteredList
    }

    private func refMaimai(_ all: [MaimaiSongData], option: SongListFilterOptions, searchText: String,
                           favList: String, playedId: [Int], bestScores: [Int: [Int: SongListBestSummary]] = [:]) -> [MaimaiSongData] {
        var filteredList = all
        if option.onlyShowLoved {
            let favSet = SongListLogic.buildFavSet(favList: favList)
            filteredList = filteredList.filter { favSet.contains(String($0.musicId)) }
        }
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            let genreMap = Dictionary(genreList.map { ($0.genre, $0.title) }, uniquingKeysWith: { first, _ in first })
            filteredList = filteredList.filter {
                $0.title.localizedCaseInsensitiveContains(trimmed) ||
                $0.basicInfo.artist.localizedCaseInsensitiveContains(trimmed) ||
                $0.basicInfo.genre.localizedCaseInsensitiveContains(trimmed) ||
                (genreMap[$0.basicInfo.genre]?.localizedCaseInsensitiveContains(trimmed) ?? false)
            }
        }
        if option.hideNotPlayed {
            filteredList = filteredList.filter { playedId.contains($0.musicId) }
        }
        if option.hideUtage {
            filteredList = filteredList.filter { $0.basicInfo.genre != "宴会場" }
        }
        if !option.levelSelection.isEmpty {
            filteredList = filteredList.filter { entry in anyCommonElements(lhs: entry.level, rhs: option.levelSelection) }
        }
        if !option.versionSelection.isEmpty {
            let versionIndexes = option.versionSelection.map { selection in (versionList.first { version in version.title == selection }?.version ?? 0) / 100 }
            filteredList = filteredList.filter { entry in versionIndexes.contains(entry.basicInfo.version / 100) }
        }
        if !option.genreSelection.isEmpty {
            let genreOrigNames = option.genreSelection.map { selection in genreList.first { genre in genre.title == selection }?.genre ?? "" }
            filteredList = filteredList.filter { entry in genreOrigNames.contains(entry.basicInfo.genre) }
        }

        if !option.sortEnabled { return filteredList }
        let isUtage: (MaimaiSongData) -> Bool = { $0.basicInfo.genre == "宴会場" }

        switch option.sortBy {
        case .level:
            filteredList = filteredList.sorted { a, b in
                let aU = isUtage(a), bU = isUtage(b)
                if aU != bU { return !aU }
                if aU && bU { return false }
                let la = a.getNumericLevelByLevelIndex(option.sortDifficulty)
                let lb = b.getNumericLevelByLevelIndex(option.sortDifficulty)
                return option.sortOrientation == .descent ? la > lb : la < lb
            }
        case .constant:
            filteredList = filteredList.sorted { a, b in
                let aU = isUtage(a), bU = isUtage(b)
                if aU != bU { return !aU }
                if aU && bU { return false }
                let ca = a.constants.getOrNull(option.sortDifficulty)
                let cb = b.constants.getOrNull(option.sortDifficulty)
                return option.sortOrientation == .descent ? ca > cb : ca < cb
            }
        case .score:
            filteredList = filteredList.sorted { a, b in
                let aU = isUtage(a), bU = isUtage(b)
                if aU != bU { return !aU }
                if aU && bU { return false }
                let sa = bestScores[a.musicId]?[option.sortDifficulty]?.numericScore
                let sb = bestScores[b.musicId]?[option.sortDifficulty]?.numericScore
                switch (sa, sb) {
                case let (va?, vb?):
                    return option.sortOrientation == .descent ? va > vb : va < vb
                case (_?, nil):
                    return true
                case (nil, _?):
                    return false
                case (nil, nil):
                    return false
                }
            }
        case .bpm:
            filteredList = filteredList.sorted { a, b in
                option.sortOrientation == .descent ? a.basicInfo.bpm > b.basicInfo.bpm : a.basicInfo.bpm < b.basicInfo.bpm
            }
        case .release:
            filteredList = filteredList.sorted { a, b in
                if a.basicInfo.version == b.basicInfo.version { return false }
                return option.sortOrientation == .descent
                    ? a.basicInfo.version > b.basicInfo.version
                    : a.basicInfo.version < b.basicInfo.version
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
        o { $0.sortEnabled = true; $0.sortBy = .release; $0.sortOrientation = .descent }
        o { $0.sortEnabled = true; $0.sortBy = .release; $0.sortOrientation = .ascent; $0.hideUtage = false; $0.hideWorldsEnd = false }
        for d in 0..<5 {
            for orient in [CFQSortMethod.ascent, .descent] {
                o { $0.sortEnabled = true; $0.sortBy = .level; $0.sortOrientation = orient; $0.sortDifficulty = d }
                o { $0.sortEnabled = true; $0.sortBy = .constant; $0.sortOrientation = orient; $0.sortDifficulty = d; $0.hideUtage = false; $0.hideWorldsEnd = false }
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
            let ctx = SongListFilter.MaimaiContext(favList: favList, playedIds: playedIds,
                                                   versionList: versionList, genreList: genreList)
            for s in searches {
                let expected = refMaimai(maiSongs, option: opt, searchText: s, favList: favList, playedId: playedIds).map(\.musicId)
                let actual = SongListFilter.maimai(songs: maiSongs, option: opt, searchText: s, context: ctx).map(\.musicId)
                XCTAssertEqual(actual, expected, "opt=\(opt) search=\(s)")
            }
        }
    }

    func testMaimaiDescentLevelAndConstantFixTypo() {
        var opt = SongListFilterOptions()
        opt.sortEnabled = true
        opt.sortDifficulty = 3 // Master
        opt.hideUtage = true

        let ctx = SongListFilter.MaimaiContext(favList: "", playedIds: [],
                                               versionList: versionList, genreList: genreList)

        // Master levels: 4(13), 2(12+), 10001(12), 5(11+), 1(11)
        opt.sortBy = .level
        opt.sortOrientation = .descent
        let levelDesc = SongListFilter.maimai(songs: maiSongs, option: opt, searchText: "", context: ctx).map(\.musicId)
        XCTAssertEqual(levelDesc, [4, 2, 10001, 5, 1])

        // Master constants: 4(13.4), 2(12.7), 10001(12.1), 5(11.8), 1(11.2)
        opt.sortBy = .constant
        opt.sortOrientation = .descent
        let constDesc = SongListFilter.maimai(songs: maiSongs, option: opt, searchText: "", context: ctx).map(\.musicId)
        XCTAssertEqual(constDesc, [4, 2, 10001, 5, 1])

        // Constant ascending: 1(11.2), 5(11.8), 10001(12.1), 2(12.7), 4(13.4)
        opt.sortOrientation = .ascent
        let constAsc = SongListFilter.maimai(songs: maiSongs, option: opt, searchText: "", context: ctx).map(\.musicId)
        XCTAssertEqual(constAsc, [1, 5, 10001, 2, 4])
    }

    func testSpecialChartsAlwaysSortLastWithStrictWeakOrdering() {
        let multiUtage = [
            mai(301, "Utage A", genre: "宴会場", level: ["14?", "", "", "", ""], constants: [0]),
            mai(1, "Normal Low", level: ["1", "2", "3", "11", "13"], constants: [1, 2, 3, 11.2, 13.0]),
            mai(302, "Utage B", genre: "宴会場", level: ["15?", "", "", "", ""], constants: [0]),
            mai(2, "Normal High", level: ["1", "2", "3", "14", "15"], constants: [1, 2, 3, 14.3, 15.0]),
            mai(303, "Utage C", genre: "宴会場", level: ["13?", "", "", "", ""], constants: [0])
        ]
        let maiScores: [Int: [Int: SongListBestSummary]] = [
            1: [3: .maimai(achievements: 100.5, grade: "SSS+")],
            2: [3: .maimai(achievements: 99.1, grade: "SS")],
            301: [3: .maimai(achievements: 101.0, grade: "SSS+")]
        ]

        for sortKey in [CFQSortKey.level, .constant, .score] {
            for orient in [CFQSortMethod.ascent, .descent] {
                var opt = SongListFilterOptions()
                opt.hideUtage = false
                opt.sortEnabled = true
                opt.sortBy = sortKey
                opt.sortOrientation = orient
                opt.sortDifficulty = 3

                let ctx = SongListFilter.MaimaiContext(
                    favList: "", playedIds: [],
                    versionList: versionList, genreList: genreList, bestScores: maiScores
                )
                let result = SongListFilter.maimai(songs: multiUtage, option: opt, searchText: "", context: ctx)
                XCTAssertEqual(result.prefix(2).map(\.basicInfo.genre).allSatisfy { $0 != "宴会場" }, true)
                XCTAssertEqual(Set(result.suffix(3).map(\.musicId)), Set([301, 302, 303]),
                               "All Utage charts must sort last for \(sortKey) \(orient)")
            }
        }

        let multiWE = [
            chu(8001, "WE 1", levels: ["", "", "", "", ""], constants: [0, 0, 0, 0, 0]),
            chu(1, "Chu Low", levels: ["1", "2", "3", "11", "13"], constants: [1, 2, 3, 11.1, 13.0]),
            chu(8002, "WE 2", levels: ["", "", "", "", ""], constants: [0, 0, 0, 0, 0]),
            chu(2, "Chu High", levels: ["1", "2", "3", "14+", "15"], constants: [1, 2, 3, 14.7, 15.0])
        ]
        let chuScores: [Int: [Int: SongListBestSummary]] = [
            1: [3: .chunithm(score: 1_009_000, grade: "SSS+")],
            2: [3: .chunithm(score: 990_000, grade: "S")],
            8001: [3: .chunithm(score: 1_010_000, grade: "SSS+")]
        ]

        for sortKey in [CFQSortKey.level, .constant, .score] {
            for orient in [CFQSortMethod.ascent, .descent] {
                var opt = SongListFilterOptions()
                opt.hideWorldsEnd = false
                opt.sortEnabled = true
                opt.sortBy = sortKey
                opt.sortOrientation = orient
                opt.sortDifficulty = 3

                let ctx = SongListFilter.ChunithmContext(favList: "", playedIds: [], bestScores: chuScores)
                let result = SongListFilter.chunithm(songs: multiWE, option: opt, searchText: "", context: ctx)
                XCTAssertEqual(Set(result.suffix(2).map(\.musicID)), Set([8001, 8002]),
                               "All World's End charts must sort last for \(sortKey) \(orient)")
            }
        }
    }

    func testScoreSortingUnplayedAlwaysLast() {
        let maiScores: [Int: [Int: SongListBestSummary]] = [
            1: [3: .maimai(achievements: 99.5123, grade: "SS+")],
            2: [3: .maimai(achievements: 100.8500, grade: "SSS+")],
            4: [3: .maimai(achievements: 97.4000, grade: "S")]
            // 10001 and 5 are unplayed on Master (diff 3)
        ]

        var opt = SongListFilterOptions()
        opt.sortEnabled = true
        opt.sortBy = .score
        opt.sortDifficulty = 3
        opt.hideUtage = true

        let ctxMai = SongListFilter.MaimaiContext(
            favList: "", playedIds: [1, 2, 4],
            versionList: versionList, genreList: genreList, bestScores: maiScores
        )

        opt.sortOrientation = .descent
        let maiDesc = SongListFilter.maimai(songs: maiSongs, option: opt, searchText: "", context: ctxMai).map(\.musicId)
        XCTAssertEqual(Array(maiDesc.prefix(3)), [2, 1, 4])
        XCTAssertEqual(Set(maiDesc.suffix(2)), Set([10001, 5]))

        opt.sortOrientation = .ascent
        let maiAsc = SongListFilter.maimai(songs: maiSongs, option: opt, searchText: "", context: ctxMai).map(\.musicId)
        XCTAssertEqual(Array(maiAsc.prefix(3)), [4, 1, 2])
        XCTAssertEqual(Set(maiAsc.suffix(2)), Set([10001, 5]))

        let chuScores: [Int: [Int: SongListBestSummary]] = [
            1: [3: .chunithm(score: 1_008_100, grade: "SSS")],
            3: [3: .chunithm(score: 1_009_500, grade: "SSS+")],
            5: [3: .chunithm(score: 985_000, grade: "S")]
            // 2 and 4 are unplayed on Master
        ]
        let ctxChu = SongListFilter.ChunithmContext(favList: "", playedIds: [1, 3, 5], bestScores: chuScores)

        opt.sortOrientation = .descent
        let chuDesc = SongListFilter.chunithm(songs: chuSongs, option: opt, searchText: "", context: ctxChu).map(\.musicID)
        XCTAssertEqual(Array(chuDesc.prefix(3)), [3, 1, 5])
        XCTAssertEqual(Set(chuDesc.suffix(2)), Set([2, 4]))

        opt.sortOrientation = .ascent
        let chuAsc = SongListFilter.chunithm(songs: chuSongs, option: opt, searchText: "", context: ctxChu).map(\.musicID)
        XCTAssertEqual(Array(chuAsc.prefix(3)), [5, 1, 3])
        XCTAssertEqual(Set(chuAsc.suffix(2)), Set([2, 4]))
    }

    func testRandomSortPreservesElementsAndUsesShuffle() {
        var opt = SongListFilterOptions()
        opt.sortEnabled = true
        opt.sortBy = .level
        opt.sortOrientation = .random
        opt.sortDifficulty = 3

        let chuCtx = SongListFilter.ChunithmContext(favList: "", playedIds: [])
        let chuReversed = SongListFilter.chunithm(
            songs: chuSongs,
            option: opt,
            searchText: "",
            context: chuCtx,
            shuffle: { $0.reversed() }
        ).map(\.musicID)
        XCTAssertEqual(chuReversed, [5, 4, 3, 2, 1])

        let chuDefault = SongListFilter.chunithm(songs: chuSongs, option: opt, searchText: "", context: chuCtx).map(\.musicID)
        XCTAssertEqual(Set(chuDefault), Set([1, 2, 3, 4, 5]))
        XCTAssertEqual(chuDefault.count, 5)

        let maiCtx = SongListFilter.MaimaiContext(
            favList: "", playedIds: [],
            versionList: versionList, genreList: genreList
        )
        let maiReversed = SongListFilter.maimai(
            songs: maiSongs,
            option: opt,
            searchText: "",
            context: maiCtx,
            shuffle: { $0.reversed() }
        ).map(\.musicId)
        XCTAssertEqual(maiReversed, [5, 4, 2, 10001, 1])

        let maiDefault = SongListFilter.maimai(songs: maiSongs, option: opt, searchText: "", context: maiCtx).map(\.musicId)
        XCTAssertEqual(Set(maiDefault), Set([1, 10001, 2, 4, 5]))
        XCTAssertEqual(maiDefault.count, 5)
    }

    func testSearchMatchesTitleArtistAndGenre() {
        let opt = SongListFilterOptions()
        let chuCtx = SongListFilter.ChunithmContext(favList: "", playedIds: [])
        let byChuGenre = SongListFilter.chunithm(songs: chuSongs, option: opt, searchText: "  g3 ", context: chuCtx)
        XCTAssertEqual(byChuGenre.map(\.musicID), [4])

        let maiCtx = SongListFilter.MaimaiContext(
            favList: "", playedIds: [],
            versionList: versionList, genreList: genreList
        )
        let byMaiRawGenre = SongListFilter.maimai(songs: maiSongs, option: opt, searchText: "g3", context: maiCtx)
        XCTAssertEqual(byMaiRawGenre.map(\.musicId), [4])

        let byMaiDisplayGenre = SongListFilter.maimai(songs: maiSongs, option: opt, searchText: "G-THREE", context: maiCtx)
        XCTAssertEqual(byMaiDisplayGenre.map(\.musicId), [4])
    }

    func testLovedFilterNonEmpty() {
        var opt = SongListFilterOptions(); opt.sortEnabled = false; opt.onlyShowLoved = true
        let ctx = SongListFilter.ChunithmContext(favList: "1,3", playedIds: [])
        XCTAssertEqual(SongListFilter.chunithm(songs: chuSongs, option: opt, searchText: "", context: ctx).map(\.musicID), [1, 3])
    }

    func testDuplicateTitles() {
        XCTAssertEqual(SongListFilter.duplicateTitles(in: maiSongs), ["Alpha"])
        XCTAssertEqual(SongListFilter.duplicateTitles(in: []), [])
    }

    // MARK: Batch 5: count path, missing charts, deterministic shuffle

    func testCountMatchesFilterCountForAllOptions() {
        let chuCtx = SongListFilter.ChunithmContext(favList: favList, playedIds: playedIds)
        let maiCtx = SongListFilter.MaimaiContext(favList: favList, playedIds: playedIds,
                                                  versionList: versionList, genreList: genreList)
        for opt in options() {
            for s in searches {
                XCTAssertEqual(
                    SongListFilter.count(songs: chuSongs, option: opt, searchText: s, context: chuCtx),
                    SongListFilter.chunithm(songs: chuSongs, option: opt, searchText: s, context: chuCtx).count,
                    "chunithm \(opt) \(s)"
                )
                XCTAssertEqual(
                    SongListFilter.count(songs: maiSongs, option: opt, searchText: s, context: maiCtx),
                    SongListFilter.maimai(songs: maiSongs, option: opt, searchText: s, context: maiCtx).count,
                    "maimai \(opt) \(s)"
                )
            }
        }
    }

    func testMissingTargetChartSortsAfterExistingChartsInBothDirections() {
        // diff 4 (Re:Master / Ultima) missing for some songs
        let songs = [
            mai(1, "NoReM A", level: ["2", "5", "8", "11", ""], constants: [2, 5, 8, 11, 0]),
            mai(2, "HasReM Low", level: ["2", "5", "8", "11", "12"], constants: [2, 5, 8, 11, 12.0]),
            mai(3, "NoReM B", level: ["2", "5", "8", "11"], constants: [2, 5, 8, 11]),
            mai(4, "HasReM High", level: ["2", "5", "8", "11", "14"], constants: [2, 5, 8, 11, 14.2]),
            mai(5, "Utage", genre: "宴会場", level: ["14?", "", "", "", ""], constants: [0])
        ]
        let scores: [Int: [Int: SongListBestSummary]] = [
            2: [4: .maimai(achievements: 98.0, grade: "S")],
            4: [4: .maimai(achievements: 100.0, grade: "SSS")]
        ]
        let ctx = SongListFilter.MaimaiContext(
            favList: "", playedIds: [2, 4], versionList: versionList, genreList: genreList, bestScores: scores
        )
        for key in [CFQSortKey.level, .constant, .score] {
            for orient in [CFQSortMethod.ascent, .descent] {
                var opt = SongListFilterOptions()
                opt.hideUtage = false
                opt.sortEnabled = true
                opt.sortBy = key
                opt.sortOrientation = orient
                opt.sortDifficulty = 4
                let ids = SongListFilter.maimai(songs: songs, option: opt, searchText: "", context: ctx).map(\.musicId)
                XCTAssertEqual(Set(ids.prefix(2)), Set([2, 4]), "\(key) \(orient)")
                XCTAssertEqual(ids.prefix(2).first, orient == .descent ? 4 : 2, "\(key) \(orient)")
                XCTAssertEqual(Array(ids.suffix(3)), [1, 3, 5], "missing in source order, then special: \(key) \(orient)")
            }
        }

        let chus = [
            chu(1, "NoUlt", levels: ["1", "2", "7", "11", "14"]),
            chu(2, "Ult", levels: ["1", "2", "7", "11", "14"]),
            chu(3, "Ult2", levels: ["1", "2", "7", "11", "15"])
        ]
        var noUltima = chus[0]
        noUltima.charts.ultima.enabled = false
        let chuSongsList = [noUltima, chus[1], chus[2]]
        let chuScores: [Int: [Int: SongListBestSummary]] = [2: [4: .chunithm(score: 1_000_000, grade: "SS")]]
        let chuCtx = SongListFilter.ChunithmContext(favList: "", playedIds: [2], bestScores: chuScores)
        for key in [CFQSortKey.level, .constant, .score] {
            for orient in [CFQSortMethod.ascent, .descent] {
                var opt = SongListFilterOptions()
                opt.sortEnabled = true
                opt.sortBy = key
                opt.sortOrientation = orient
                opt.sortDifficulty = 4
                let ids = SongListFilter.chunithm(songs: chuSongsList, option: opt, searchText: "", context: chuCtx).map(\.musicID)
                XCTAssertEqual(ids.last, 1, "missing Ultima last: \(key) \(orient)")
            }
        }
    }

    func testSeededShuffleIsDeterministicPerSeed() {
        let many = (1...40).map { mai($0, "Song \($0)") }
        var opt = SongListFilterOptions()
        opt.sortEnabled = true
        opt.sortOrientation = .random
        let ctx = SongListFilter.MaimaiContext(favList: "", playedIds: [], versionList: versionList, genreList: genreList)

        func order(_ seed: UInt64, search: String = "") -> [Int] {
            SongListFilter.maimai(songs: many, option: opt, searchText: search, context: ctx, shuffleSeed: seed).map(\.musicId)
        }
        let first = order(7)
        XCTAssertEqual(first, order(7), "same seed, same order")
        XCTAssertEqual(Set(first), Set(many.map(\.musicId)))
        XCTAssertNotEqual(first, order(8), "new seed reshuffles")
        XCTAssertNotEqual(first, many.map(\.musicId))

        // A search narrows the list without changing the relative order of the survivors.
        let narrowed = order(7, search: "Song 1")
        XCTAssertEqual(narrowed, first.filter { narrowed.contains($0) })

        let chus = (1...40).map { chu($0, "Chu \($0)") }
        let chuCtx = SongListFilter.ChunithmContext(favList: "", playedIds: [])
        func chuOrder(_ seed: UInt64) -> [Int] {
            SongListFilter.chunithm(songs: chus, option: opt, searchText: "", context: chuCtx, shuffleSeed: seed).map(\.musicID)
        }
        XCTAssertEqual(chuOrder(3), chuOrder(3))
        XCTAssertNotEqual(chuOrder(3), chuOrder(4))
    }

    func testReleaseSortingMaimaiAndChunithm() {
        // Maimai: version descending / ascending, preserving source order on equal version, including Utage when visible.
        let maiReleaseSongs = [
            mai(10, "Old A", version: 10000),
            mai(20, "New A", version: 15000),
            mai(11, "Old B", version: 10000),
            mai(30, "Utage Mid", genre: "宴会場", version: 12000, level: ["15?", "", "", "", ""], constants: [0]),
            mai(21, "New B", version: 15000),
            mai(40, "Latest", version: 15100)
        ]
        let maiCtx = SongListFilter.MaimaiContext(
            favList: "", playedIds: [],
            versionList: versionList, genreList: genreList
        )
        var maiOpt = SongListFilterOptions()
        maiOpt.sortEnabled = true
        maiOpt.sortBy = .release
        maiOpt.hideUtage = false

        maiOpt.sortOrientation = .descent
        let maiDesc = SongListFilter.maimai(songs: maiReleaseSongs, option: maiOpt, searchText: "", context: maiCtx).map(\.musicId)
        XCTAssertEqual(maiDesc, [40, 20, 21, 30, 10, 11])

        maiOpt.sortOrientation = .ascent
        let maiAsc = SongListFilter.maimai(songs: maiReleaseSongs, option: maiOpt, searchText: "", context: maiCtx).map(\.musicId)
        XCTAssertEqual(maiAsc, [10, 11, 30, 20, 21, 40])

        // Chunithm: explicit versionList ordering overrides source encounter order; within version sorts by musicID (< 8000), WE = 0.
        let chuScrambled = [
            chu(201, "V3 A", from: "v3"),
            chu(8001, "WE V2 A", from: "v2", levels: ["", "", "", "", ""]),
            chu(102, "V2 High", from: "v2"),
            chu(101, "V2 Low", from: "v2"),
            chu(1, "V1 Low", from: "v1"),
            chu(2, "V1 High", from: "v1"),
            chu(8002, "WE V2 B", from: "v2", levels: ["", "", "", "", ""])
        ]
        let explicitCtx = SongListFilter.ChunithmContext(
            favList: "", playedIds: [],
            versionList: ["v1", "v2", "v3"]
        )
        var chuOpt = SongListFilterOptions()
        chuOpt.sortEnabled = true
        chuOpt.sortBy = .release
        chuOpt.hideWorldsEnd = false

        chuOpt.sortOrientation = .descent
        let chuExplicitDesc = SongListFilter.chunithm(songs: chuScrambled, option: chuOpt, searchText: "", context: explicitCtx).map(\.musicID)
        XCTAssertEqual(chuExplicitDesc, [201, 102, 101, 8001, 8002, 2, 1])

        chuOpt.sortOrientation = .ascent
        let chuExplicitAsc = SongListFilter.chunithm(songs: chuScrambled, option: chuOpt, searchText: "", context: explicitCtx).map(\.musicID)
        XCTAssertEqual(chuExplicitAsc, [1, 2, 8001, 8002, 101, 102, 201])

        // Chunithm: without explicit versionList, falls back to songs.map(\.from).unique order.
        let defaultCtx = SongListFilter.ChunithmContext(favList: "", playedIds: [])
        XCTAssertTrue(defaultCtx.versionOrder.isEmpty)

        chuOpt.hideWorldsEnd = true
        chuOpt.sortOrientation = .descent
        let chuDefaultDesc = SongListFilter.chunithm(songs: chuSongs, option: chuOpt, searchText: "", context: defaultCtx).map(\.musicID)
        XCTAssertEqual(chuDefaultDesc, [4, 3, 2, 5, 1])

        chuOpt.sortOrientation = .ascent
        let chuDefaultAsc = SongListFilter.chunithm(songs: chuSongs, option: chuOpt, searchText: "", context: defaultCtx).map(\.musicID)
        XCTAssertEqual(chuDefaultAsc, [1, 5, 2, 3, 4])
    }
}
