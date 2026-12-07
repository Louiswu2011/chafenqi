//
//  PlayerProfileHomeTests.swift
//  chafenqiTests
//
//  Batch B: pure helpers behind the redesigned profile home pages (I1 / I7).
//

import Foundation
import Testing
@testable import chafenqi

@Suite("Profile home logic")
struct ProfileHomeLogicTests {
    @Test func emptyExtraDetection() {
        #expect(ProfileHomeLogic.isMaimaiExtraEmpty(.empty))
        #expect(ProfileHomeLogic.isChunithmExtraEmpty(.empty))

        let plate = UserMaimaiNameplateEntry(name: "n", url: "u", description: "", area: "", current: true)
        let mai = UserMaimaiExtra(avatars: [], characters: [], frames: [], nameplates: [plate], partners: [], trophies: [])
        #expect(!ProfileHomeLogic.isMaimaiExtraEmpty(mai))

        let icon = UserChunithmMapIconEntry(name: "i", url: "u", current: false)
        let chu = UserChunithmExtra(characters: [], mapIcons: [icon], nameplates: [], skills: [], tickets: [], trophies: [])
        #expect(!ProfileHomeLogic.isChunithmExtraEmpty(chu))
    }

    @Test func currentSubtitle() {
        #expect(ProfileHomeLogic.currentSubtitle("星河漫游") == "当前：星河漫游")
        #expect(ProfileHomeLogic.currentSubtitle(nil) == nil)
        #expect(ProfileHomeLogic.currentSubtitle("  ") == nil)
    }

    @Test func captainSubtitle() {
        #expect(ProfileHomeLogic.captainSubtitle(name: "青柠熊", level: "312") == "队长：青柠熊 · Lv.312")
        #expect(ProfileHomeLogic.captainSubtitle(name: "青柠熊", level: "") == "队长：青柠熊")
        #expect(ProfileHomeLogic.captainSubtitle(name: nil, level: "1") == nil)
    }

    @Test(arguments: [("312", "Lv.312"), ("Lv.42", "Lv.42"), ("lv 42", "Lv.42"), ("", ""), ("  ", "")])
    func levelText(raw: String, expected: String) {
        #expect(ProfileHomeLogic.levelText(raw) == expected)
    }

    @Test func chunithmAvatarFallback() {
        #expect(ProfileHomeLogic.chunithmAvatarURL("") == "https://chunithm.wahlap.com/mobile/img/71e1e250b22e2f4f.png")
        #expect(ProfileHomeLogic.chunithmAvatarURL("https://a/b.png") == "https://a/b.png")
    }

    @Test func ratingFormatting() {
        #expect(ProfileHomeLogic.chunithmRatingText(16.484) == "16.48")
        #expect(ProfileHomeLogic.maimaiMaxRatingSubtitle(15_840) == "最高 15,840")
        #expect(ProfileHomeLogic.maimaiMaxRatingSubtitle(0) == nil)
        #expect(ProfileHomeLogic.chunithmMaxRatingSubtitle(16.52) == "最高 16.52")
        #expect(ProfileHomeLogic.chunithmMaxRatingSubtitle(0) == nil)
        #expect(ProfileHomeLogic.overpowerText(raw: 68_420.5, percent: 78.42) == ("68420.50", "78.42%"))
    }

    @Test func expProgressText() {
        #expect(ProfileHomeLogic.expProgressText(0.42) == "升级进度 42%")
        #expect(ProfileHomeLogic.expProgressText(1) == "升级进度 100%")
    }

    @Test func ticketRowTexts() {
        let tickets = [
            UserChunithmTicketEntry(name: "a", url: "", count: 3, description: ""),
            UserChunithmTicketEntry(name: "b", url: "", count: 0, description: ""),
            UserChunithmTicketEntry(name: "c", url: "", count: 2, description: ""),
        ]
        let texts = ProfileHomeLogic.ticketRowTexts(tickets)
        #expect(texts.subtitle == "2 种")
        #expect(texts.trailing == "5 张")
        let none = ProfileHomeLogic.ticketRowTexts([])
        #expect(none.subtitle == nil)
        #expect(none.trailing == "0 张")
    }

    @Test func trophyRarityLookup() {
        let mai = [
            UserMaimaiTrophyEntry(name: "A", description: "", type: "NORMAL", current: false),
            UserMaimaiTrophyEntry(name: "B", description: "", type: "RAINBOW", current: true),
        ]
        let current = ProfileHomeLogic.maimaiCurrentTrophy(infoName: "", trophies: mai)
        #expect(current?.name == "B")
        #expect(current?.rarity == .rainbow)
        #expect(ProfileHomeLogic.maimaiCurrentTrophy(infoName: "A", trophies: mai)?.rarity == .normal)
        #expect(ProfileHomeLogic.maimaiCurrentTrophy(infoName: "", trophies: []) == nil)

        let chu = [UserChunithmTrophyEntry(name: "P", type: "platinum", description: "")]
        #expect(ProfileHomeLogic.chunithmCurrentTrophy(name: "P", trophies: chu)?.rarity == .rainbow)
        // Not in the list: still shown, as a normal trophy.
        #expect(ProfileHomeLogic.chunithmCurrentTrophy(name: "X", trophies: chu)?.rarity == .normal)
        #expect(ProfileHomeLogic.chunithmCurrentTrophy(name: "", trophies: chu) == nil)
    }

    @Test func catalogSubtitle() {
        #expect(ProfileHomeLogic.catalogSubtitle(total: 4_820) == "全曲库 4,820 谱")
        #expect(ProfileHomeLogic.catalogSubtitle(total: 0) == nil)
    }
}

@Suite("Profile distribution selection")
struct ProfileDistributionSelectionTests {
    private let slices = ProfileDistribution.slices(
        game: .chunithm, dimension: .status, counts: [10, 0, 30, 60], scope: .played, totalCharts: 0
    )

    @Test func angleValueMapsToCumulativeSlice() {
        #expect(ProfileDistribution.slice(atAngleValue: 0, in: slices)?.name == "AJC")
        #expect(ProfileDistribution.slice(atAngleValue: 9.9, in: slices)?.name == "AJC")
        // The empty AJ slice is skipped.
        #expect(ProfileDistribution.slice(atAngleValue: 10, in: slices)?.name == "FC")
        #expect(ProfileDistribution.slice(atAngleValue: 39.9, in: slices)?.name == "FC")
        #expect(ProfileDistribution.slice(atAngleValue: 40, in: slices)?.name == "Clear")
        #expect(ProfileDistribution.slice(atAngleValue: 100, in: slices)?.name == "Clear")
    }

    @Test func outOfRangeAngleHasNoSlice() {
        #expect(ProfileDistribution.slice(atAngleValue: 100.5, in: slices) == nil)
        #expect(ProfileDistribution.slice(atAngleValue: -1, in: slices) == nil)
        #expect(ProfileDistribution.slice(atAngleValue: 5, in: []) == nil)
    }

    @Test func tappingTheSelectedSliceClearsSelection() {
        #expect(ProfileDistribution.toggledSelection(current: nil, tapped: "AJC") == "AJC")
        #expect(ProfileDistribution.toggledSelection(current: "AJC", tapped: "AJC") == nil)
        #expect(ProfileDistribution.toggledSelection(current: "AJC", tapped: "FC") == "FC")
    }

    @Test func selectionSurvivesOnlyWhenSliceStillExists() {
        #expect(ProfileDistribution.validSelection("AJC", in: slices) == "AJC")
        // Switching to the maimai status dimension or another scope drops stale names.
        #expect(ProfileDistribution.validSelection("未游玩", in: slices) == nil)
        #expect(ProfileDistribution.validSelection(nil, in: slices) == nil)
    }

    @Test func unplayedSliceMustBeNonEmptyToBeSelectable() {
        let all = ProfileDistribution.slices(
            game: .chunithm, dimension: .status, counts: [10, 0, 30, 60], scope: .all, totalCharts: 100
        )
        // played = 100, unplayed = 0
        #expect(ProfileDistribution.slice(atAngleValue: 99.9, in: all)?.name == "Clear")
        #expect(ProfileDistribution.slice(atAngleValue: 100, in: all)?.name == "Clear")
    }
}
