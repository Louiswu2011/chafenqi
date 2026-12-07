//
//  PlayerProfileCollectionTests.swift
//  chafenqiTests
//
//  Batch C: pure logic behind the ten collection sub pages.
//

import Foundation
import Testing
@testable import chafenqi

private func trophy(_ name: String, _ type: String, current: Bool = false) -> ProfileTrophyItem {
    ProfileTrophyItem(
        id: name, name: name, description: "desc \(name)",
        rarity: ProfileTrophyRarity(rawType: type), isCurrent: current
    )
}

private func char(_ name: String, area: String, level: String, current: Bool = false, description: String = "") -> UserMaimaiCharacterEntry {
    UserMaimaiCharacterEntry(name: name, url: "u-\(name)", description: description, level: level, area: area, current: current)
}

@Suite("Collection list filter state")
struct ProfileListFilterTests {
    @Test func freshFilterIsInactive() {
        let filter = ProfileListFilter()
        #expect(!filter.isActive)
        #expect(filter.emptyResult == .none)
    }

    @Test func queryOnlyGivesSearchEmptyState() {
        var filter = ProfileListFilter()
        filter.query = "  abc "
        #expect(filter.isActive)
        #expect(filter.emptyResult == .search("abc"))
    }

    @Test func chipFilterGivesResetEmptyState() {
        var filter = ProfileListFilter()
        filter.rarity = .gold
        #expect(filter.emptyResult == .resetFilter)
        filter.query = "x"
        #expect(filter.emptyResult == .resetFilter)
        var byArea = ProfileListFilter()
        byArea.area = "A"
        #expect(byArea.emptyResult == .resetFilter)
    }

    @Test func resetClearsEverything() {
        var filter = ProfileListFilter()
        filter.query = "x"
        filter.area = "A"
        filter.rarity = .silver
        filter.reset()
        #expect(filter == ProfileListFilter())
    }

    @Test func whitespaceQueryIsNotActive() {
        var filter = ProfileListFilter()
        filter.query = "   "
        #expect(!filter.isActive)
    }
}

@Suite("Trophy sections")
struct ProfileTrophySectionTests {
    @Test func sectionsFollowSortDirectionAndSkipEmpty() {
        let items = [trophy("n", "NORMAL"), trophy("r", "RAINBOW"), trophy("g1", "GOLD"), trophy("g2", "GOLD")]
        let down = ProfileTrophyLogic.sections(items, descending: true)
        #expect(down.map(\.rarity) == [.rainbow, .gold, .normal])
        #expect(down[1].items.map(\.name) == ["g1", "g2"])
        let up = ProfileTrophyLogic.sections(items, descending: false)
        #expect(up.map(\.rarity) == [.normal, .gold, .rainbow])
    }

    @Test func sectionTitles() {
        #expect(ProfileTrophyLogic.sectionTitle(.rainbow, game: .maimai, count: 3) == "彩虹称号 · 3 个")
        #expect(ProfileTrophyLogic.sectionTitle(.rainbow, game: .chunithm, count: 1) == "白金称号 · 1 个")
        #expect(ProfileTrophyLogic.sectionTitle(.bronze, game: .maimai, count: 12) == "铜称号 · 12 个")
        #expect(ProfileTrophyLogic.sectionTitle(.normal, game: .chunithm, count: 2) == "普通称号 · 2 个")
    }

    @Test func sortLabels() {
        #expect(ProfileTrophyLogic.sortLabel(descending: true) == "稀有度降序")
        #expect(ProfileTrophyLogic.sortLabel(descending: false) == "稀有度升序")
    }

    @Test func copiedMessage() {
        #expect(ProfileTrophyLogic.copiedMessage("夏日") == "已复制称号「夏日」")
    }

    @Test func filterWithStateAppliesRarityAndQuery() {
        let items = [trophy("alpha", "GOLD"), trophy("beta", "GOLD"), trophy("alpha2", "NORMAL")]
        var filter = ProfileListFilter()
        filter.rarity = .gold
        filter.query = "ALPHA"
        #expect(ProfileTrophyLogic.filtered(items, filter: filter).map(\.name) == ["alpha"])
        filter.reset()
        #expect(ProfileTrophyLogic.filtered(items, filter: filter).count == 3)
    }
}

@Suite("Maimai partner list")
struct ProfileMaimaiPartnerLogicTests {
    @Test func areaFilterAndSearch() {
        let list = [char("A", area: "东京", level: "10"), char("B", area: "大阪", level: "20"), char("C", area: "东京", level: "5")]
        var filter = ProfileListFilter()
        filter.area = "东京"
        #expect(ProfileMaimaiPartnerLogic.filtered(list, filter: filter).map(\.name) == ["A", "C"])
        filter.query = "c"
        #expect(ProfileMaimaiPartnerLogic.filtered(list, filter: filter).map(\.name) == ["C"])
        filter.reset()
        filter.query = "大阪"
        #expect(ProfileMaimaiPartnerLogic.filtered(list, filter: filter).map(\.name) == ["B"])
    }

    @Test func levelSortIsDescendingAndNumeric() {
        let list = [char("A", area: "x", level: "9"), char("B", area: "x", level: "100"), char("C", area: "x", level: "Lv.20")]
        #expect(ProfileMaimaiPartnerLogic.sortedByLevel(list).map(\.name) == ["B", "C", "A"])
    }

    @Test func areaSectionsKeepFirstAppearanceOrder() {
        let list = [char("A", area: "东京", level: "1"), char("B", area: "大阪", level: "2"), char("C", area: "东京", level: "3")]
        let groups = ProfileMaimaiPartnerLogic.areaSections(list)
        #expect(groups.map(\.area) == ["东京", "大阪"])
        #expect(groups[0].items.map(\.name) == ["C", "A"])
    }

    @Test func joinedFlagFollowsCurrent() {
        #expect(ProfileMaimaiPartnerLogic.isInParty(char("A", area: "x", level: "1", current: true)))
        #expect(!ProfileMaimaiPartnerLogic.isInParty(char("A", area: "x", level: "1")))
    }

    @Test func headersAndRowDescription() {
        #expect(ProfileMaimaiPartnerLogic.areaHeader(area: "东京", count: 3) == "东京 · 3 名")
        #expect(ProfileMaimaiPartnerLogic.levelHeader(count: 5) == "按等级降序 · 共 5 名")
        #expect(ProfileMaimaiPartnerLogic.rowDescription(area: "东京", description: "简介", showArea: false) == "简介")
        #expect(ProfileMaimaiPartnerLogic.rowDescription(area: "东京", description: "简介", showArea: true) == "东京 · 简介")
        #expect(ProfileMaimaiPartnerLogic.rowDescription(area: "东京", description: "", showArea: true) == "东京")
        #expect(ProfileMaimaiPartnerLogic.rowDescription(area: "东京", description: "", showArea: false) == "")
    }

    @Test func sortLabels() {
        #expect(ProfileMaimaiPartnerLogic.Sort.area.label == "按区域排序")
        #expect(ProfileMaimaiPartnerLogic.Sort.level.label == "按等级排序")
    }
}

@Suite("Chunithm collection pages")
struct ProfileChunithmCollectionLogicTests {
    @Test func defaultOrLevelSort() {
        let list = [("a", 3), ("b", 40), ("c", 3)]
        let byDefault = ProfileChunithmListLogic.sorted(list, sort: .defaultOrder) { $0.1 }
        #expect(byDefault.map(\.0) == ["a", "b", "c"])
        let byLevel = ProfileChunithmListLogic.sorted(list, sort: .level) { $0.1 }
        #expect(byLevel.map(\.0) == ["b", "a", "c"])
        #expect(ProfileChunithmListLogic.Sort.defaultOrder.label == "默认排序")
        #expect(ProfileChunithmListLogic.Sort.level.label == "按等级排序")
    }

    @Test func headers() {
        #expect(ProfileChunithmListLogic.characterHeader(count: 7) == "共 7 名角色")
        #expect(ProfileChunithmListLogic.skillHeader(count: 4) == "共 4 个技能")
        #expect(ProfileChunithmListLogic.mapIconHeader(count: 9) == "共 9 个地图头像")
        #expect(ProfileChunithmListLogic.nameplateHeader(count: 2) == "共 2 个名牌版")
    }

    @Test func ticketHeaderCountsHeldTickets() {
        let tickets = [
            UserChunithmTicketEntry(name: "a", url: "", count: 3, description: ""),
            UserChunithmTicketEntry(name: "b", url: "", count: 0, description: ""),
            UserChunithmTicketEntry(name: "c", url: "", count: 11, description: ""),
        ]
        #expect(ProfileChunithmListLogic.ticketHeader(tickets) == "共 14 张 · 2 种功能票")
        #expect(ProfileChunithmListLogic.ticketHeader([]) == "共 0 张 · 0 种功能票")
        #expect(ProfileChunithmListLogic.ticketCountText(5) == "×5")
    }

    @Test func characterLevelParsesRank() {
        #expect(ProfileChunithmListLogic.characterLevel(rank: "42") == 42)
        #expect(ProfileChunithmListLogic.characterLevel(rank: "") == 0)
        #expect(ProfileCollectionLogic.isMaxLevel("max"))
        #expect(ProfileCollectionLogic.isMaxLevel(" MAX "))
        #expect(ProfileCollectionLogic.isMaxLevel("99") == false)
        #expect(ProfileCollectionLogic.isMaxLevel("") == false)
        #expect(ProfileChunithmListLogic.characterSortLevel(rank: "max") == Int.max)
        #expect(ProfileChunithmListLogic.characterSortLevel(rank: "42") == 42)
        #expect(ProfileChunithmListLogic.characterSortLevel(rank: "") == 0)
        #expect(ProfileChunithmListLogic.characterLevelText(rank: "max") == "满级")
        #expect(ProfileChunithmListLogic.characterLevelText(rank: " MAX ") == "满级")
        #expect(ProfileChunithmListLogic.characterLevelText(rank: "") == "")
        #expect(ProfileChunithmListLogic.characterLevelText(rank: "  ") == "")
        #expect(ProfileChunithmListLogic.characterLevelText(rank: "42") == "LV 42")

        let ranks = ["10", "max", "99", ""]
        let sorted = ProfileChunithmListLogic.sorted(ranks, sort: .level) {
            ProfileChunithmListLogic.characterSortLevel(rank: $0)
        }
        #expect(sorted == ["max", "99", "10", ""])
    }

    @Test func skillExpansionTogglesSingleRow() {
        #expect(ProfileChunithmListLogic.toggledExpansion(current: nil, tapped: "a") == "a")
        #expect(ProfileChunithmListLogic.toggledExpansion(current: "a", tapped: "a") == nil)
        #expect(ProfileChunithmListLogic.toggledExpansion(current: "a", tapped: "b") == "b")
    }
}

@Suite("Gallery logic")
struct ProfileGalleryLogicTests {
    @Test func searchPromptDependsOnDescriptions() {
        #expect(ProfileGalleryLogic.searchPrompt(category: "姓名框", hasDescription: true) == "搜索姓名框名称或获取方式")
        #expect(ProfileGalleryLogic.searchPrompt(category: "名牌版", hasDescription: false) == "搜索名牌版名称")
    }

    @Test func captionFallsBackToArea() {
        #expect(ProfileGalleryLogic.caption(description: "拿到", area: "东京") == "拿到")
        #expect(ProfileGalleryLogic.caption(description: "", area: "东京") == "东京")
        #expect(ProfileGalleryLogic.caption(description: "", area: "") == nil)
    }

    @Test func areaChipsOnlyWhenMoreThanOneArea() {
        #expect(ProfileGalleryLogic.showsAreaChips(areas: ["a"]) == false)
        #expect(ProfileGalleryLogic.showsAreaChips(areas: ["a", "b"]))
        #expect(ProfileGalleryLogic.showsAreaChips(areas: []) == false)
    }

    @Test func filterByAreaAndQuery() {
        let items = [("p1", "东京", "x"), ("p2", "大阪", "y"), ("p3", "东京", "z")]
        var filter = ProfileListFilter()
        filter.area = "东京"
        let byArea = ProfileGalleryLogic.filtered(items, filter: filter, area: { $0.1 }, fields: { [$0.0, $0.2] })
        #expect(byArea.map(\.0) == ["p1", "p3"])
        filter.query = "Z"
        let both = ProfileGalleryLogic.filtered(items, filter: filter, area: { $0.1 }, fields: { [$0.0, $0.2] })
        #expect(both.map(\.0) == ["p3"])
    }

    @Test func galleryHeader() {
        #expect(ProfileGalleryLogic.header(category: "背景板", count: 6) == "共 6 个背景板")
    }

    @Test func currentBadgeText() {
        #expect(ProfileGalleryLogic.currentBadge == "当前装备")
    }
}
