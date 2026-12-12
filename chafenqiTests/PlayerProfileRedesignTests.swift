//
//  PlayerProfileRedesignTests.swift
//  chafenqiTests
//
//  Batch A: pure logic behind the redesigned player profile (A3-A7).
//

import Foundation
import UIKit
import Testing
@testable import chafenqi

// MARK: - Formatting

@Suite("Profile formatting")
struct ProfileFormatTests {
    @Test(arguments: [(0, "0"), (999, "999"), (1_000, "1,000"), (4_820, "4,820"), (1_234_567, "1,234,567"), (-4_820, "-4,820")])
    func groupedInteger(value: Int, expected: String) {
        #expect(ProfileFormat.grouped(value) == expected)
    }

    @Test(arguments: [(0.0, "0.0%"), (0.25545, "25.5%"), (1.0, "100.0%"), (0.13319, "13.3%"), (0.034, "3.4%")])
    func percentOneDecimal(fraction: Double, expected: String) {
        #expect(ProfileFormat.percent(fraction) == expected)
    }
}

// MARK: - A3 distribution

@Suite("Profile distribution")
struct ProfileDistributionTests {
    private let counts = [100, 164, 90, 120, 80, 50, 38]   // sum 642

    @Test func dimensionNames() {
        #expect(ProfileDistribution.names(game: .maimai, dimension: .rank) == ["SSS+", "SSS", "SS+", "SS", "S+", "S", "其他"])
        #expect(ProfileDistribution.names(game: .maimai, dimension: .status) == ["AP+", "AP", "FC+", "FC", "Clear"])
        #expect(ProfileDistribution.names(game: .chunithm, dimension: .rank) == ["SSS+", "SSS", "SS+", "SS", "S+", "S", "其他"])
        #expect(ProfileDistribution.names(game: .chunithm, dimension: .status) == ["AJC", "AJ", "FC", "Clear", "未通关"])
    }

    @Test func playedScopeSlices() {
        let slices = ProfileDistribution.slices(
            game: .chunithm, dimension: .rank, counts: counts, scope: .played, totalCharts: 4_820
        )
        #expect(slices.map(\.name) == ["SSS+", "SSS", "SS+", "SS", "S+", "S", "其他"])
        #expect(slices.map(\.count) == counts)
        #expect(Set(slices.map(\.colorKey)).count == 7)
        #expect(ProfileFixtures.approx(slices.map(\.fraction).reduce(0, +), 1))
        #expect(ProfileFixtures.approx(slices[1].fraction, 164.0 / 642.0))
    }

    @Test func allScopeAppendsUnplayedSlice() {
        let slices = ProfileDistribution.slices(
            game: .chunithm, dimension: .rank, counts: counts, scope: .all, totalCharts: 4_820
        )
        #expect(slices.count == 8)
        let last = slices[7]
        #expect(last.name == "未游玩")
        #expect(last.colorKey == "unplayed")
        #expect(last.count == 4_820 - 642)
        #expect(ProfileFixtures.approx(slices[1].fraction, 164.0 / 4_820.0))
        #expect(ProfileFixtures.approx(slices.map(\.fraction).reduce(0, +), 1))
    }

    @Test func unplayedNeverGoesNegative() {
        let slices = ProfileDistribution.slices(
            game: .chunithm, dimension: .rank, counts: counts, scope: .all, totalCharts: 100
        )
        #expect(slices.last?.count == 0)
        #expect(ProfileFixtures.approx(slices.map(\.fraction).reduce(0, +), 1))
    }

    @Test func zeroTotalsDoNotProduceNaN() {
        let played = ProfileDistribution.slices(
            game: .maimai, dimension: .status, counts: [0, 0, 0, 0, 0], scope: .played, totalCharts: 0
        )
        #expect(played.allSatisfy { $0.fraction == 0 })
        let all = ProfileDistribution.slices(
            game: .maimai, dimension: .status, counts: [0, 0, 0, 0, 0], scope: .all, totalCharts: 0
        )
        #expect(all.allSatisfy { $0.fraction == 0 })
        #expect(ProfileDistribution.center(slices: all, selected: nil, scope: .all)
            == ProfileDistributionCenter(primary: "0.0%", secondary: "0 / 0"))
    }

    @Test func shortCountArraysArePaddedAndLongOnesTruncated() {
        let short = ProfileDistribution.slices(game: .chunithm, dimension: .status, counts: [3, 1], scope: .played, totalCharts: 0)
        #expect(short.map(\.count) == [3, 1, 0, 0, 0])
        let long = ProfileDistribution.slices(game: .chunithm, dimension: .status, counts: [1, 2, 3, 4, 5, 6], scope: .played, totalCharts: 0)
        #expect(long.map(\.count) == [1, 2, 3, 4, 5])
    }

    @Test func centerTextPlayedScope() {
        let slices = ProfileDistribution.slices(game: .chunithm, dimension: .rank, counts: counts, scope: .played, totalCharts: 4_820)
        #expect(ProfileDistribution.center(slices: slices, selected: nil, scope: .played)
            == ProfileDistributionCenter(primary: "642", secondary: "已游玩谱面"))
        #expect(ProfileDistribution.center(slices: slices, selected: "SSS", scope: .played)
            == ProfileDistributionCenter(primary: "164", secondary: "SSS · 25.5%"))
    }

    @Test func centerTextAllScope() {
        let slices = ProfileDistribution.slices(game: .chunithm, dimension: .rank, counts: counts, scope: .all, totalCharts: 4_820)
        #expect(ProfileDistribution.center(slices: slices, selected: nil, scope: .all)
            == ProfileDistributionCenter(primary: "13.3%", secondary: "642 / 4,820"))
        #expect(ProfileDistribution.center(slices: slices, selected: "SSS", scope: .all)
            == ProfileDistributionCenter(primary: "3.4%", secondary: "164 / 4,820"))
        #expect(ProfileDistribution.center(slices: slices, selected: "未游玩", scope: .all)
            == ProfileDistributionCenter(primary: "86.7%", secondary: "4,178 / 4,820"))
    }

    @Test func unknownSelectionFallsBackToOverview() {
        let slices = ProfileDistribution.slices(game: .chunithm, dimension: .rank, counts: counts, scope: .played, totalCharts: 4_820)
        #expect(ProfileDistribution.center(slices: slices, selected: "nope", scope: .played).primary == "642")
    }

    @Test func maimaiTotalChartsSkipsEmptyLevels() {
        let songs = [
            ProfileFixtures.maiSong(1, levels: ["5", "8", "11", "13", ""]),
            ProfileFixtures.maiSong(2, levels: ["4", "7", "10", "12"]),
        ]
        #expect(ProfileDistribution.maimaiTotalCharts(songs: songs) == 8)
        #expect(ProfileDistribution.maimaiTotalCharts(songs: []) == 0)
    }

    @Test func chunithmTotalChartsCountsEnabledNonWorldsEnd() {
        var disabled = ProfileFixtures.chuSong(2, levels: ["4", "7", "10", "13", ""])
        disabled.charts.advanced.enabled = false
        let songs = [
            ProfileFixtures.chuSong(1, levels: ["4", "7", "10", "13", "14"], worldsEndEnabled: true),   // 5 (WE excluded)
            disabled,                                                                                    // 3 basic/expert/master + ultima disabled
            ProfileFixtures.chuSong(3, levels: ["4", "7", "10", "13", ""]),                              // 4
        ]
        #expect(ProfileDistribution.chunithmTotalCharts(songs: songs) == 5 + 3 + 4)
    }

    @Test func maimaiTotalChartsExcludesUtageAndInvalidLevels() {
        let songs = [
            ProfileFixtures.maiSong(1, levels: ["13", "16", "", "?"]),
            ProfileFixtures.maiSong(100_001, type: "UTAGE", genre: "宴会場", levels: ["14", "15?"]),
        ]
        #expect(ProfileDistribution.maimaiTotalCharts(songs: songs) == 1)
    }

    @Test func chunithmTotalChartsRequiresEnabledAndValidLevel() {
        var song = ProfileFixtures.chuSong(1, levels: ["4", "7", "", "?", ""])
        song.charts.advanced.enabled = false
        song.charts.expert.enabled = true
        song.charts.master.enabled = true
        #expect(ProfileDistribution.chunithmTotalCharts(songs: [song]) == 1)
    }
}

// MARK: - A4 trophies

@Suite("Profile trophies")
struct ProfileTrophyTests {
    @Test(arguments: [
        ("RAINBOW", ProfileTrophyRarity.rainbow), ("GOLD", .gold), ("SILVER", .silver), ("BRONZE", .bronze), ("NORMAL", .normal),
        ("platinum", .rainbow), ("gold", .gold), ("silver", .silver), ("copper", .bronze), ("normal", .normal),
        ("Rainbow", .rainbow), ("", .normal), ("???", .normal),
    ])
    func rawTypeMapping(raw: String, expected: ProfileTrophyRarity) {
        #expect(ProfileTrophyRarity(rawType: raw) == expected)
    }

    @Test func displayNamesPerGame() {
        #expect(ProfileTrophyRarity.rainbow.displayName(for: .maimai) == "虹")
        #expect(ProfileTrophyRarity.rainbow.displayName(for: .chunithm) == "白金")
        #expect(ProfileTrophyRarity.gold.displayName(for: .maimai) == "金")
        #expect(ProfileTrophyRarity.silver.displayName(for: .chunithm) == "银")
        #expect(ProfileTrophyRarity.bronze.displayName(for: .maimai) == "铜")
        #expect(ProfileTrophyRarity.normal.displayName(for: .chunithm) == "普通")
        #expect(ProfileTrophyRarity.filterOrder == [.rainbow, .gold, .silver, .bronze, .normal])
        #expect(ProfileTrophyRarity.rainbow > ProfileTrophyRarity.gold)
    }

    private func maimaiItems() -> [ProfileTrophyItem] {
        ProfileTrophyLogic.items(maimai: [
            .init(name: "Alpha", description: "Clear any song", type: "NORMAL", current: false),
            .init(name: "Beta", description: "Get SSS", type: "GOLD", current: true),
            .init(name: "Gamma", description: "play 100 times", type: "RAINBOW", current: false),
            .init(name: "Delta", description: "Get ABC rank", type: "GOLD", current: false),
            .init(name: "Alpha", description: "dup name", type: "BRONZE", current: false),
        ])
    }

    @Test func itemsKeepCurrentFlagAndUniqueIDs() {
        let items = maimaiItems()
        #expect(items.map(\.isCurrent) == [false, true, false, false, false])
        #expect(Set(items.map(\.id)).count == items.count)
    }

    @Test func chunithmCurrentMatchesByNameOnce() {
        let items = ProfileTrophyLogic.items(chunithm: [
            .init(name: "A", type: "normal", description: ""),
            .init(name: "B", type: "gold", description: ""),
            .init(name: "B", type: "gold", description: ""),
        ], currentName: "B")
        #expect(items.map(\.isCurrent) == [false, true, false])
        let none = ProfileTrophyLogic.items(chunithm: [.init(name: "A", type: "normal", description: "")], currentName: nil)
        #expect(none.map(\.isCurrent) == [false])
    }

    @Test func sortDescendingIsStableWithinRarity() {
        let sorted = ProfileTrophyLogic.sorted(maimaiItems(), descending: true)
        #expect(sorted.map(\.name) == ["Gamma", "Beta", "Delta", "Alpha", "Alpha"])
        #expect(sorted.map(\.rarity) == [.rainbow, .gold, .gold, .bronze, .normal])
    }

    @Test func sortAscendingIsStableWithinRarity() {
        let sorted = ProfileTrophyLogic.sorted(maimaiItems(), descending: false)
        #expect(sorted.map(\.rarity) == [.normal, .bronze, .gold, .gold, .rainbow])
        #expect(sorted.map(\.name) == ["Alpha", "Alpha", "Beta", "Delta", "Gamma"])
    }

    @Test func filterByRarityAndQuery() {
        let items = maimaiItems()
        #expect(ProfileTrophyLogic.filtered(items, rarity: .gold, query: "").map(\.name) == ["Beta", "Delta"])
        #expect(ProfileTrophyLogic.filtered(items, rarity: nil, query: "").count == 5)
        #expect(ProfileTrophyLogic.filtered(items, rarity: nil, query: "  ").count == 5)
        #expect(ProfileTrophyLogic.filtered(items, rarity: nil, query: "abc").map(\.name) == ["Delta"])
        #expect(ProfileTrophyLogic.filtered(items, rarity: nil, query: "ALPHA").count == 2)
        #expect(ProfileTrophyLogic.filtered(items, rarity: .gold, query: "sss").map(\.name) == ["Beta"])
        #expect(ProfileTrophyLogic.filtered(items, rarity: .rainbow, query: "alpha").isEmpty)
    }

    @Test func countsIncludeAll() {
        let counts = ProfileTrophyLogic.counts(maimaiItems())
        #expect(counts.all == 5)
        #expect(counts.byRarity[.gold] == 2)
        #expect(counts.byRarity[.rainbow] == 1)
        #expect(counts.byRarity[.silver] ?? 0 == 0)
        #expect(counts.byRarity[.normal] == 1)
    }
}

// MARK: - A5 collections

@Suite("Profile collections")
struct ProfileCollectionTests {
    private struct Row: Equatable {
        let name: String
        let area: String
        let level: Int
        let note: String
    }

    private let rows = [
        Row(name: "Mai", area: "Tokyo", level: 20, note: "first"),
        Row(name: "Rin", area: "Osaka", level: 312, note: "second"),
        Row(name: "Ann", area: "Tokyo", level: 312, note: "third"),
        Row(name: "Zed", area: "Kyoto", level: 5, note: "Hidden gem"),
    ]

    @Test func stableIDDiffersForSameNameAndURLAtDifferentIndex() {
        let a = ProfileCollectionLogic.stableID(name: "X", url: "u", index: 0)
        let b = ProfileCollectionLogic.stableID(name: "X", url: "u", index: 1)
        #expect(a != b)
        #expect(a == ProfileCollectionLogic.stableID(name: "X", url: "u", index: 0))
        #expect(a != ProfileCollectionLogic.stableID(name: "Y", url: "u", index: 0))
    }

    @Test func searchMatchesAnyFieldCaseInsensitively() {
        let fields: (Row) -> [String] = { [$0.name, $0.note, $0.area] }
        #expect(ProfileCollectionLogic.search(rows, query: "", fields: fields).count == 4)
        #expect(ProfileCollectionLogic.search(rows, query: "   ", fields: fields).count == 4)
        #expect(ProfileCollectionLogic.search(rows, query: "mai", fields: fields).map(\.name) == ["Mai"])
        #expect(ProfileCollectionLogic.search(rows, query: "HIDDEN", fields: fields).map(\.name) == ["Zed"])
        #expect(ProfileCollectionLogic.search(rows, query: "tokyo", fields: fields).map(\.name) == ["Mai", "Ann"])
        #expect(ProfileCollectionLogic.search(rows, query: "nothing", fields: fields).isEmpty)
    }

    @Test(arguments: [("312", 312), ("Lv.45", 45), ("  7 ", 7), ("", 0), ("abc", 0), ("1,024", 1024)])
    func levelValueParsing(raw: String, expected: Int) {
        #expect(ProfileCollectionLogic.levelValue(raw) == expected)
    }

    @Test func levelStringsCompareNumericallyNotLexically() {
        let strings = ["9", "10", "312", "45"]
        let sorted = ProfileCollectionLogic.sortedByLevel(strings, level: ProfileCollectionLogic.levelValue)
        #expect(sorted == ["312", "45", "10", "9"])
    }

    @Test func sortByLevelIsStable() {
        let desc = ProfileCollectionLogic.sortedByLevel(rows, level: \.level)
        #expect(desc.map(\.name) == ["Rin", "Ann", "Mai", "Zed"])
        let asc = ProfileCollectionLogic.sortedByLevel(rows, descending: false, level: \.level)
        #expect(asc.map(\.name) == ["Zed", "Mai", "Rin", "Ann"])
    }

    @Test func areasAreUniqueInFirstAppearanceOrder() {
        #expect(ProfileCollectionLogic.areas(rows, area: \.area) == ["Tokyo", "Osaka", "Kyoto"])
    }

    @Test func groupByAreaKeepsFirstAppearanceOrderAndSortsByLevelInside() {
        let groups = ProfileCollectionLogic.groupedByArea(rows, area: \.area, level: \.level)
        #expect(groups.map(\.area) == ["Tokyo", "Osaka", "Kyoto"])
        #expect(groups[0].items.map(\.name) == ["Ann", "Mai"])
        #expect(groups[1].items.map(\.name) == ["Rin"])
        #expect(ProfileCollectionLogic.groupedByArea([Row](), area: \.area, level: \.level).isEmpty)
    }

    @Test func ticketSummaryCountsOnlyHeldTickets() {
        let tickets: [UserChunithmTicketEntry] = [
            .init(name: "A", url: "", count: 5, description: ""),
            .init(name: "B", url: "", count: 0, description: ""),
            .init(name: "C", url: "", count: 9, description: ""),
        ]
        let summary = ProfileCollectionLogic.ticketSummary(tickets)
        #expect(summary.total == 14)
        #expect(summary.kinds == 2)
        let empty = ProfileCollectionLogic.ticketSummary([])
        #expect(empty.total == 0 && empty.kinds == 0)
    }
}

// MARK: - A6 misc

@Suite("Profile misc helpers")
struct ProfileMiscTests {
    @Test(arguments: [
        ("104892173604", "1048-9217-3604"),
        ("10489", "1048-9"),
        ("1048", "1048"),
        ("", ""),
        ("1048-9217", "1048-9217"),
        ("ABCD1234", "ABCD1234"),
        ("1048 9217", "1048 9217"),
    ])
    func friendCodeFormatting(raw: String, expected: String) {
        #expect(ProfileMisc.formatFriendCode(raw) == expected)
    }

    @Test(arguments: [(0.42, 0.42), (42.0, 0.42), (-1.0, 0.0), (150.0, 1.0), (0.0, 0.0), (1.0, 1.0), (100.0, 1.0), (Double.nan, 0.0)])
    func expClamping(raw: Double, expected: Double) {
        #expect(ProfileFixtures.approx(ProfileMisc.clampedExp(raw), expected))
    }

    @Test func statuesShowOnlyWhenAnyPositive() {
        #expect(!ProfileMisc.showsStatues(silver: 0, gold: 0, rainbow: 0))
        #expect(ProfileMisc.showsStatues(silver: 0, gold: 0, rainbow: 1))
        #expect(ProfileMisc.showsStatues(silver: 2, gold: 1, rainbow: 0))
    }

    private func character(_ name: String, url: String, current: Bool) -> UserMaimaiCharacterEntry {
        .init(name: name, url: url, description: "", level: "1", area: "", current: current)
    }

    @Test func lookupsReturnNilWithoutMatch() {
        #expect(ProfileLookup.currentNameplate([]) == nil)
        #expect(ProfileLookup.currentFrame([]) == nil)
        #expect(ProfileLookup.currentTrophy([]) == nil)
        let plate = UserMaimaiNameplateEntry(name: "P", url: "u", description: "", area: "", current: false)
        #expect(ProfileLookup.currentNameplate([plate]) == nil)
        #expect(ProfileLookup.captain(characters: [], captainURL: "x") == nil)
    }

    @Test func lookupsFindFirstCurrent() {
        let a = UserMaimaiNameplateEntry(name: "A", url: "a", description: "", area: "", current: false)
        let b = UserMaimaiNameplateEntry(name: "B", url: "b", description: "", area: "", current: true)
        #expect(ProfileLookup.currentNameplate([a, b])?.name == "B")
        let f = UserMaimaiFrameEntry(name: "F", url: "f", description: "", area: "", current: true)
        #expect(ProfileLookup.currentFrame([f])?.name == "F")
        let t = UserMaimaiTrophyEntry(name: "T", description: "", type: "GOLD", current: true)
        #expect(ProfileLookup.currentTrophy([t])?.name == "T")
    }

    @Test func partyIsCurrentCharactersWithCaptainFirst() {
        let chars = [
            character("A", url: "a", current: true),
            character("B", url: "b", current: false),
            character("C", url: "c", current: true),
            character("D", url: "d", current: true),
        ]
        #expect(ProfileLookup.party(characters: chars, captainURL: "c").map(\.name) == ["C", "A", "D"])
        #expect(ProfileLookup.captain(characters: chars, captainURL: "c")?.name == "C")
    }

    @Test func partyKeepsOrderWhenCaptainDoesNotMatch() {
        let chars = [
            character("A", url: "a", current: true),
            character("B", url: "b", current: false),
            character("C", url: "c", current: true),
        ]
        #expect(ProfileLookup.party(characters: chars, captainURL: "zzz").map(\.name) == ["A", "C"])
        #expect(ProfileLookup.captain(characters: chars, captainURL: "zzz") == nil)
        // A matching URL on a character outside the party must not pull it in.
        #expect(ProfileLookup.party(characters: chars, captainURL: "b").map(\.name) == ["A", "C"])
    }

    @Test func resolvedMaimaiCaptainCoversMatchedUnmatchedEmptyAndFallback() {
        let chars = [
            character("A", url: "a", current: true),
            character("B", url: "b", current: false),
            character("C", url: "c", current: true),
        ]

        let matched = ProfileLookup.resolveMaimaiCaptain(characters: chars, captainURL: "c")
        #expect(matched.party.map(\.name) == ["C", "A"])
        #expect(matched.captain.member?.name == "C")
        #expect(matched.captain.confirmedIndex == 0)
        #expect(matched.captain.avatarURL == URL(string: "c"))
        #expect(matched.captain.previewTitle == "C")
        #expect(matched.captain.previewSubtitle == "Lv.1")

        let unmatched = ProfileLookup.resolveMaimaiCaptain(characters: chars, captainURL: "zzz")
        #expect(unmatched.party.map(\.name) == ["A", "C"])
        #expect(unmatched.captain.member == nil)
        #expect(unmatched.captain.confirmedIndex == nil)
        #expect(unmatched.captain.avatarURL == URL(string: "zzz"))
        #expect(unmatched.captain.previewTitle == "当前头像")
        #expect(unmatched.captain.previewSubtitle == nil)

        let emptyPartyWithURL = ProfileLookup.resolveMaimaiCaptain(characters: [], captainURL: "zzz")
        #expect(emptyPartyWithURL.party.isEmpty)
        #expect(emptyPartyWithURL.captain.member == nil)
        #expect(emptyPartyWithURL.captain.confirmedIndex == nil)
        #expect(emptyPartyWithURL.captain.avatarURL == URL(string: "zzz"))
        #expect(emptyPartyWithURL.captain.previewTitle == "当前头像")

        let fallback = ProfileLookup.resolveMaimaiCaptain(characters: chars, captainURL: "")
        #expect(fallback.party.map(\.name) == ["A", "C"])
        #expect(fallback.captain.member?.name == "A")
        #expect(fallback.captain.confirmedIndex == 0)
        #expect(fallback.captain.avatarURL == URL(string: "a"))
        #expect(fallback.captain.previewTitle == "A")

        let emptyAll = ProfileLookup.resolveMaimaiCaptain(characters: [], captainURL: "")
        #expect(emptyAll.captain.member == nil)
        #expect(emptyAll.captain.confirmedIndex == nil)
        #expect(emptyAll.captain.avatarURL == nil)
    }
}

// MARK: - A7 clear list state

@Suite("Profile clear list state")
struct ProfileClearListStateTests {
    @Test func unplayedStartsCollapsedGradesStartExpanded() {
        let state = ProfileClearListState(levelIndex: 3)
        #expect(state.levelIndex == 3)
        #expect(state.rankFilter == nil)
        #expect(state.isCollapsed(.unplayed))
        #expect(!state.isCollapsed(.grade(0)))
    }

    @Test func toggleCollapseFlipsBothWays() {
        var state = ProfileClearListState()
        state.toggleCollapse(.grade(2))
        #expect(state.isCollapsed(.grade(2)))
        state.toggleCollapse(.grade(2))
        #expect(!state.isCollapsed(.grade(2)))
        state.toggleCollapse(.unplayed)
        #expect(!state.isCollapsed(.unplayed))
    }

    @Test func tappingTheSameChipTwiceClearsTheFilter() {
        var state = ProfileClearListState()
        state.toggleFilter(.grade(1))
        #expect(state.rankFilter == .grade(1))
        state.toggleFilter(.grade(4))
        #expect(state.rankFilter == .grade(4))
        state.toggleFilter(.grade(4))
        #expect(state.rankFilter == nil)
    }

    @Test func filteredGroupStartsExpandedEvenIfPreviouslyCollapsed() {
        var state = ProfileClearListState()
        #expect(state.isCollapsed(.unplayed))
        state.toggleFilter(.unplayed)
        #expect(state.rankFilter == .unplayed)
        #expect(!state.isCollapsed(.unplayed))
        // Clearing filter keeps the expanded state; selectLevel resets defaults.
        state.toggleFilter(.unplayed)
        #expect(state.rankFilter == nil)
        #expect(!state.isCollapsed(.unplayed))
    }

    @Test func filteredGroupCanBeCollapsedAndExpandedWhileFiltered() {
        var state = ProfileClearListState()
        state.toggleFilter(.unplayed)
        #expect(!state.isCollapsed(.unplayed))

        state.toggleCollapse(.unplayed)
        #expect(state.isCollapsed(.unplayed))

        state.toggleCollapse(.unplayed)
        #expect(!state.isCollapsed(.unplayed))
    }

    @Test func switchingLevelResetsFilterAndFolds() {
        var state = ProfileClearListState(levelIndex: 2)
        state.toggleFilter(.grade(0))
        state.toggleCollapse(.grade(3))
        state.toggleCollapse(.unplayed)   // user expanded unplayed
        state.selectLevel(5)
        #expect(state.levelIndex == 5)
        #expect(state.rankFilter == nil)
        #expect(!state.isCollapsed(.grade(3)))
        #expect(state.isCollapsed(.unplayed))
    }

    @Test func reselectingTheSameLevelKeepsState() {
        var state = ProfileClearListState(levelIndex: 2)
        state.toggleFilter(.grade(0))
        state.selectLevel(2)
        #expect(state.rankFilter == .grade(0))
    }

    @Test func visibleGroupsSkipEmptyOnesAndRespectFilter() {
        var state = ProfileClearListState()
        let counts = [0, 3, 0, 2, 0, 0, 1]
        #expect(state.visibleGroups(gradeCounts: counts, unplayedCount: 4)
            == [.grade(1), .grade(3), .grade(6), .unplayed])
        #expect(state.visibleGroups(gradeCounts: counts, unplayedCount: 0)
            == [.grade(1), .grade(3), .grade(6)])
        state.toggleFilter(.grade(3))
        #expect(state.visibleGroups(gradeCounts: counts, unplayedCount: 4) == [.grade(3)])
        state.toggleFilter(.grade(3))
        state.toggleFilter(.grade(2))   // empty group
        #expect(state.visibleGroups(gradeCounts: counts, unplayedCount: 4).isEmpty)
    }

    @Test func defaultLevelPrefersHighestPlayedLevel() {
        #expect(ProfileClearListState.defaultLevelIndex(playedCounts: [0, 2, 0, 5, 0], totalCounts: [4, 4, 4, 4, 4]) == 3)
    }

    @Test func defaultLevelFallsBackToFirstLevelWithCharts() {
        #expect(ProfileClearListState.defaultLevelIndex(playedCounts: [0, 0, 0], totalCounts: [0, 6, 2]) == 1)
        #expect(ProfileClearListState.defaultLevelIndex(playedCounts: [], totalCounts: []) == 0)
        #expect(ProfileClearListState.defaultLevelIndex(playedCounts: [0, 0], totalCounts: [0, 0]) == 0)
    }
}

// MARK: - Nameplate transparent edge trimming

@Suite("Profile image trim")
struct ProfileImageTrimTests {
    /// RGBA image of `width x height` whose pixels are opaque only inside `opaque` (pixel coordinates, top-left origin).
    private static func makeImage(width: Int, height: Int, opaque: CGRect?, alpha: UInt8 = 255) -> CGImage {
        var data = [UInt8](repeating: 0, count: width * height * 4)
        if let opaque {
            for y in Int(opaque.minY)..<Int(opaque.maxY) {
                for x in Int(opaque.minX)..<Int(opaque.maxX) {
                    let i = (y * width + x) * 4
                    data[i] = alpha; data[i + 1] = 0; data[i + 2] = 0; data[i + 3] = alpha
                }
            }
        }
        let provider = CGDataProvider(data: Data(data) as CFData)!
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
        )!
    }

    @Test func boundsOfTransparentMargins() {
        // Mirrors a nameplate with a soft shadow: nothing on the right 4px and bottom 14px.
        let image = Self.makeImage(width: 576, height: 228, opaque: CGRect(x: 0, y: 0, width: 572, height: 214))
        #expect(ProfileImageTrim.opaqueBounds(of: image) == CGRect(x: 0, y: 0, width: 572, height: 214))
    }

    @Test func boundsOfCenteredContent() {
        let image = Self.makeImage(width: 100, height: 50, opaque: CGRect(x: 10, y: 5, width: 80, height: 40))
        #expect(ProfileImageTrim.opaqueBounds(of: image) == CGRect(x: 10, y: 5, width: 80, height: 40))
    }

    @Test func fullyOpaqueKeepsFullRect() {
        let image = Self.makeImage(width: 60, height: 20, opaque: CGRect(x: 0, y: 0, width: 60, height: 20))
        #expect(ProfileImageTrim.opaqueBounds(of: image) == CGRect(x: 0, y: 0, width: 60, height: 20))
    }

    @Test func fullyTransparentHasNoBounds() {
        let image = Self.makeImage(width: 60, height: 20, opaque: nil)
        #expect(ProfileImageTrim.opaqueBounds(of: image) == nil)
    }

    @Test func faintShadowBelowThresholdIsIgnored() {
        let image = Self.makeImage(width: 40, height: 40, opaque: CGRect(x: 0, y: 0, width: 40, height: 40), alpha: 30)
        #expect(ProfileImageTrim.opaqueBounds(of: image) == nil)
    }

    @Test func trimmedImageHasOpaqueSizeAndPointScale() {
        let cg = Self.makeImage(width: 200, height: 100, opaque: CGRect(x: 0, y: 0, width: 190, height: 80))
        let image = UIImage(cgImage: cg, scale: 2, orientation: .up)
        let trimmed = ProfileImageTrim.trimmed(image)
        #expect(trimmed.cgImage?.width == 190)
        #expect(trimmed.cgImage?.height == 80)
        #expect(trimmed.scale == 2)
    }

    @Test func untrimmedWhenNothingToCrop() {
        let cg = Self.makeImage(width: 50, height: 20, opaque: CGRect(x: 0, y: 0, width: 50, height: 20))
        let image = UIImage(cgImage: cg)
        #expect(ProfileImageTrim.trimmed(image) === image)
    }

    @Test func tinyOpaqueRegionIsNotCropped() {
        // A mostly transparent image must not collapse to a sliver.
        let cg = Self.makeImage(width: 100, height: 100, opaque: CGRect(x: 40, y: 40, width: 10, height: 10))
        let image = UIImage(cgImage: cg)
        #expect(ProfileImageTrim.trimmed(image) === image)
    }
}
