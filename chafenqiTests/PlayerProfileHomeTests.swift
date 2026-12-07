//
//  PlayerProfileHomeTests.swift
//  chafenqiTests
//
//  Batch B: pure helpers behind the redesigned profile home pages (I1 / I7).
//

import Foundation
import SwiftUI
import UIKit
import AlertToast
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

        let hiddenOnlyMai = UserMaimaiExtra(
            avatars: [UserMaimaiAvatarEntry(name: "a", url: "u", description: "", area: "", current: false)],
            characters: [],
            frames: [],
            nameplates: [],
            partners: [UserMaimaiPartnerEntry(name: "p", url: "u", description: "", current: false)],
            trophies: []
        )
        #expect(ProfileHomeLogic.isMaimaiExtraEmpty(hiddenOnlyMai))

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

    @Test func availabilitySeparatesInfoStatsAndCollections() {
        let song = ProfileFixtures.maiSong(1, levels: ["13"])
        let catalogOnlyCustom = CFQNUser.Maimai.Custom(orig: [], recent: [], infos: [], list: [song])
        let catalogOnlyAvail = ProfileHomeLogic.maimaiAvailability(
            info: nil, best: [], custom: catalogOnlyCustom, extra: .empty
        )
        #expect(catalogOnlyAvail == ProfileAvailability(hasInfo: false, hasStats: false, hasCollections: false))
        #expect(catalogOnlyAvail.hasAny == false)
        #expect(ProfileHomeLogic.shouldShowClearAndDistribution(availability: catalogOnlyAvail, catalogTotal: catalogOnlyCustom.catalogChartCount))

        let best = [ProfileFixtures.maiBest(song, levelIndex: 0, achievements: 100.5)]
        let statsCustom = CFQNUser.Maimai.Custom(orig: best, recent: [], infos: [], list: [song])
        let statsOnlyAvail = ProfileHomeLogic.maimaiAvailability(
            info: nil, best: best, custom: statsCustom, extra: .empty
        )
        #expect(statsOnlyAvail == ProfileAvailability(hasInfo: false, hasStats: true, hasCollections: false))
        #expect(statsOnlyAvail.hasAny)
        #expect(ProfileHomeLogic.shouldShowProfileContent(isPremium: true, availability: statsOnlyAvail))
        #expect(ProfileHomeLogic.shouldShowProfileContent(isPremium: false, availability: statsOnlyAvail) == false)

        let hiddenExtra = UserMaimaiExtra(
            avatars: [UserMaimaiAvatarEntry(name: "a", url: "u", description: "", area: "", current: false)],
            characters: [], frames: [], nameplates: [], partners: [], trophies: []
        )
        let hiddenOnlyAvail = ProfileHomeLogic.maimaiAvailability(
            info: nil, best: [], custom: CFQNUser.Maimai.Custom(), extra: hiddenExtra
        )
        #expect(hiddenOnlyAvail.hasAny == false)

        let chuSong = ProfileFixtures.chuSong(1, levels: ["", "", "", "13", ""])
        let chuBest = [ProfileFixtures.chuBest(chuSong, levelIndex: 3, score: 1_000_000)]
        let chuStatsAvail = ProfileHomeLogic.chunithmAvailability(
            info: nil, best: chuBest, custom: CFQNUser.Chunithm.Custom(), extra: .empty
        )
        #expect(chuStatsAvail == ProfileAvailability(hasInfo: false, hasStats: true, hasCollections: false))
        #expect(chuStatsAvail.hasAny)

        let chuIcon = UserChunithmMapIconEntry(name: "i", url: "u", current: false)
        let chuExtra = UserChunithmExtra(characters: [], mapIcons: [chuIcon], nameplates: [], skills: [], tickets: [], trophies: [])
        let chuCollAvail = ProfileHomeLogic.chunithmAvailability(
            info: nil, best: [], custom: CFQNUser.Chunithm.Custom(), extra: chuExtra
        )
        #expect(chuCollAvail == ProfileAvailability(hasInfo: false, hasStats: false, hasCollections: true))
    }

    @Test func chunithmCharacterSubtitleHandlesMaxAndEmpty() {
        #expect(ProfileHomeLogic.chunithmCurrentCharacterSubtitle(name: "企鹅", rank: "max") == "当前：企鹅 · 满级")
        #expect(ProfileHomeLogic.chunithmCurrentCharacterSubtitle(name: "企鹅", rank: "42") == "当前：企鹅 · LV 42")
        #expect(ProfileHomeLogic.chunithmCurrentCharacterSubtitle(name: "企鹅", rank: "") == "当前：企鹅")
        #expect(ProfileHomeLogic.chunithmCurrentCharacterSubtitle(name: nil, rank: "max") == nil)
        #expect(ProfileHomeLogic.chunithmCurrentCharacterSubtitle(name: "", rank: "") == nil)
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

    @Test func chunithmNotClearSliceIsSelectable() {
        let withNotClear = ProfileDistribution.slices(
            game: .chunithm, dimension: .status, counts: [10, 0, 30, 40, 20], scope: .played, totalCharts: 0
        )
        #expect(withNotClear.last?.name == "未通关")
        #expect(ProfileDistribution.slice(atAngleValue: 85, in: withNotClear)?.name == "未通关")
        let notClearColor = ProfileDistributionPalette.color(colorKey: "status-4", game: .chunithm)
        let otherRankColor = ProfileDistributionPalette.color(colorKey: "rank-6", game: .maimai)
        let unplayedColor = ProfileDistributionPalette.color(colorKey: ProfileDistribution.unplayedColorKey, game: .chunithm)
        #expect(notClearColor != unplayedColor)
        #expect(otherRankColor != unplayedColor)
        #expect(notClearColor != Color(.systemGray3))
    }

    @Test func sectorTapTogglesSelectionAndZeroSlicesAreNotInteractive() {
        let withZero = ProfileDistribution.slices(
            game: .chunithm, dimension: .status, counts: [10, 0, 30, 60, 0], scope: .played, totalCharts: 0
        )
        let ajc = withZero[0]
        let ajZero = withZero[1]
        #expect(ProfileDistribution.isLegendInteractive(ajc))
        #expect(ProfileDistribution.isLegendInteractive(ajZero) == false)

        // Tapping a zero-count slice does not select it.
        #expect(ProfileDistribution.toggledSelection(current: nil, tappedSlice: ajZero) == nil)
        #expect(ProfileDistribution.toggledSelection(current: "AJC", tappedSlice: ajZero) == "AJC")

        // Ring angle tap selects on first tap and clears when tapped again.
        let afterFirstTap = ProfileDistribution.selectionAfterAngleTap(5.0, current: nil, in: withZero)
        #expect(afterFirstTap == "AJC")
        let afterSecondTap = ProfileDistribution.selectionAfterAngleTap(5.0, current: afterFirstTap, in: withZero)
        #expect(afterSecondTap == nil)
        let switchedTap = ProfileDistribution.selectionAfterAngleTap(25.0, current: afterFirstTap, in: withZero)
        #expect(switchedTap == "FC")
        #expect(ProfileDistribution.selectionAfterAngleTap(200.0, current: "FC", in: withZero) == "FC")

        // Accessibility label contains name, grouped count, and percent.
        let largeSlices = ProfileDistribution.slices(
            game: .maimai, dimension: .rank, counts: [1_234, 0, 0, 0, 0, 0, 0], scope: .played, totalCharts: 0
        )
        let label = ProfileDistribution.legendAccessibilityLabel(for: largeSlices[0])
        #expect(label.contains("SSS+"))
        #expect(label.contains("1,234"))
        #expect(label.contains("100.0%"))
    }

    @Test func distributionLayoutStacksOnNarrowOrAccessibilitySize() {
        #expect(ProfileDistribution.stacksVertically(availableWidth: 320, isAccessibilitySize: false) == false)
        #expect(ProfileDistribution.stacksVertically(availableWidth: 260, isAccessibilitySize: false))
        #expect(ProfileDistribution.stacksVertically(availableWidth: 500, isAccessibilitySize: true))
    }

    @Test func mapIconGridMinWidthAdaptsToAccessibilityAndRegularWidth() {
        let compactWidth = ProfileChunithmListLogic.mapIconMinTileWidth(isAccessibilitySize: false, isRegularWidth: false)
        let regularWidth = ProfileChunithmListLogic.mapIconMinTileWidth(isAccessibilitySize: false, isRegularWidth: true)
        let accessibilityWidth = ProfileChunithmListLogic.mapIconMinTileWidth(isAccessibilitySize: true, isRegularWidth: false)
        #expect(compactWidth < regularWidth)
        #expect(accessibilityWidth > compactWidth)
    }
}

@Suite("Accessible text color contrast (PP18)")
struct ProfileAccessibleContrastTests {
    private static func blendedOverWhite(_ fg: SongRGBColor, alpha: Double) -> SongRGBColor {
        SongRGBColor(
            r: 1.0 * (1.0 - alpha) + fg.r * alpha,
            g: 1.0 * (1.0 - alpha) + fg.g * alpha,
            b: 1.0 * (1.0 - alpha) + fg.b * alpha
        )
    }

    @Test func lightModeThemeAndPillTextColorsMeetWCAGAA() {
        let maimaiText = SongGameTheme.maimai.accessibleTextRGB(for: .light)
        #expect(maimaiText == SongRGBColor(hex: 0x175CD3))
        #expect(maimaiText.contrastRatio(with: .white) >= 4.5)
        let maimaiSoftBg = Self.blendedOverWhite(SongGameTheme.maimai.primaryRGB(for: .light), alpha: 0.14)
        #expect(maimaiText.contrastRatio(with: maimaiSoftBg) >= 4.5)

        let chuText = SongGameTheme.chunithm.accessibleTextRGB(for: .light)
        #expect(chuText == SongRGBColor(hex: 0x8A5600))
        #expect(chuText.contrastRatio(with: .white) >= 4.5)
        let chuSoftBg = Self.blendedOverWhite(SongGameTheme.chunithm.primaryRGB(for: .light), alpha: 0.14)
        #expect(chuText.contrastRatio(with: chuSoftBg) >= 4.5)

        let countPillLight = ProfileCountPill.foregroundRGB(for: .light)
        #expect(countPillLight == SongRGBColor(hex: 0x166534))
        #expect(countPillLight.contrastRatio(with: .white) >= 4.5)
        let greenTintBg = Self.blendedOverWhite(SongRGBColor(hex: 0x34C759), alpha: 0.14)
        #expect(countPillLight.contrastRatio(with: greenTintBg) >= 4.5)
    }

    @Test func darkModeThemeTextColorsKeepHighContrast() {
        let darkSurface = SongRGBColor(hex: 0x1C1C1E)
        let maimaiDark = SongGameTheme.maimai.accessibleTextRGB(for: .dark)
        #expect(maimaiDark == SongGameTheme.maimai.primaryRGB(for: .dark))
        #expect(maimaiDark.contrastRatio(with: darkSurface) >= 4.5)

        let chuDark = SongGameTheme.chunithm.accessibleTextRGB(for: .dark)
        #expect(chuDark == SongGameTheme.chunithm.primaryRGB(for: .dark))
        #expect(chuDark.contrastRatio(with: darkSurface) >= 4.5)
    }
}

@Suite("Profile loaded image, preview state, and saver single-flight")
struct ProfileImageBatch2Tests {
    private static func sampleImage() -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4)).image { context in
            UIColor.systemBlue.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 4, height: 4))
        }
    }

    @Test func loadedImageBindsToExactURLAndReconcilesOnChangeOrNil() throws {
        let urlA = try #require(URL(string: "https://example.com/a.png"))
        let urlB = try #require(URL(string: "https://example.com/b.png"))
        let loaded = ProfileLoadedImage(url: urlA, image: Self.sampleImage())

        #expect(loaded.image(matching: urlA) != nil)
        #expect(loaded.image(matching: urlB) == nil)
        #expect(loaded.image(matching: nil) == nil)

        #expect(ProfileLoadedImage.reconciled(loaded, for: urlA) == loaded)
        #expect(ProfileLoadedImage.reconciled(loaded, for: urlB) == nil)
        #expect(ProfileLoadedImage.reconciled(loaded, for: nil) == nil)
    }

    @Test func previewSaveStateRequiresMatchingURLAndNotSaving() throws {
        let urlA = try #require(URL(string: "https://example.com/a.png"))
        let urlB = try #require(URL(string: "https://example.com/b.png"))
        let loadedA = ProfileLoadedImage(url: urlA, image: Self.sampleImage())

        let emptyState = ProfilePreviewSaveState.resolve(url: nil, loadedImage: loadedA, phase: .empty, isSaving: false)
        #expect(emptyState == .empty)
        #expect(emptyState.isSaveEnabled == false)

        let staleWhileLoading = ProfilePreviewSaveState.resolve(url: urlB, loadedImage: loadedA, phase: .loading, isSaving: false)
        #expect(staleWhileLoading == .loading)
        #expect(staleWhileLoading.isSaveEnabled == false)

        let failedState = ProfilePreviewSaveState.resolve(url: urlA, loadedImage: nil, phase: .failed, isSaving: false)
        #expect(failedState == .failed)
        #expect(failedState.isSaveEnabled == false)

        let savingState = ProfilePreviewSaveState.resolve(url: urlA, loadedImage: loadedA, phase: .loaded, isSaving: true)
        #expect(savingState == .saving)
        #expect(savingState.isSaveEnabled == false)

        let readyState = ProfilePreviewSaveState.resolve(url: urlA, loadedImage: loadedA, phase: .loaded, isSaving: false)
        #expect(readyState == .ready)
        #expect(readyState.isSaveEnabled)
    }

    @Test func toastEventsCarryDistinctIdentities() {
        let first = ProfileToastEvent(isSuccess: true, title: "已保存")
        let second = ProfileToastEvent(isSuccess: true, title: "已保存")
        #expect(first.id != second.id)
        #expect(first != second)
    }

    @Test @MainActor func alertToastModelPresentKeepsShowTrueAcrossConsecutiveToasts() {
        let model = AlertToastModel()
        model.present(AlertToast(displayMode: .hud, type: .complete(.green), title: "第一条"))
        #expect(model.show)

        model.present(AlertToast(displayMode: .hud, type: .complete(.green), title: "第二条"))
        #expect(model.show)

        model.toast = AlertToast(displayMode: .hud, type: .complete(.green), title: "第三条")
        #expect(model.show)
    }

    @Test @MainActor func imageSaverEnforcesSingleFlightAndValidatesURL() throws {
        var capturedCompletions: [(Error?) -> Void] = []
        var feedbacks: [ProfileToastEvent] = []
        let saver = ProfileImageSaver(
            writeImage: { _, completion in
                capturedCompletions.append(completion)
            },
            onFeedback: { event in
                feedbacks.append(event)
            }
        )

        let urlA = try #require(URL(string: "https://example.com/a.png"))
        let urlB = try #require(URL(string: "https://example.com/b.png"))
        let img1 = Self.sampleImage()
        let img2 = Self.sampleImage()

        // Mismatched URL is rejected before starting a write
        saver.save(ProfileLoadedImage(url: urlA, image: img1), expectedURL: urlB)
        #expect(capturedCompletions.isEmpty)
        #expect(saver.isSaving == false)
        #expect(feedbacks.count == 1)
        #expect(feedbacks[0].isSuccess == false)

        // Start first write
        saver.save(ProfileLoadedImage(url: urlA, image: img1), expectedURL: urlA)
        #expect(saver.isSaving)
        #expect(capturedCompletions.count == 1)

        // Re-entrant tap while saving is ignored
        saver.save(img2)
        #expect(capturedCompletions.count == 1)
        #expect(saver.isSaving)
        #expect(feedbacks.count == 1)

        // Complete first write with success
        capturedCompletions[0](nil)
        #expect(saver.isSaving == false)
        #expect(feedbacks.count == 2)
        #expect(feedbacks[1].isSuccess)
        #expect(feedbacks[1].title == "已保存")
        #expect(saver.lastFeedback?.id == feedbacks[1].id)

        // Next write can start and reports failure properly
        saver.save(img2)
        #expect(saver.isSaving)
        #expect(capturedCompletions.count == 2)
        enum SampleError: Error { case denied }
        capturedCompletions[1](SampleError.denied)
        #expect(saver.isSaving == false)
        #expect(feedbacks.count == 3)
        #expect(feedbacks[2].isSuccess == false)
    }
}

@Suite("Profile home performance and URL-based image saving (PP24 & PP26)")
struct ProfileHomePerformanceTests {
    private actor AsyncImageGate {
        private var continuation: CheckedContinuation<Void, Never>?
        private var waiter: CheckedContinuation<Void, Never>?

        func wait() async {
            await withCheckedContinuation { cont in
                continuation = cont
                waiter?.resume()
                waiter = nil
            }
        }

        func waitUntilEntered() async {
            if continuation != nil { return }
            await withCheckedContinuation { waiter = $0 }
        }

        func release() {
            continuation?.resume()
            continuation = nil
        }
    }

    private static func sampleImage(width: Int = 8, height: Int = 8) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { context in
            UIColor.systemTeal.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    private static func pngData(width: Int, height: Int) -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).pngData { context in
            UIColor.systemIndigo.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    @Test func catalogCountCacheSkipsCatalogScanWhenCustomCountIsReady() {
        var cache = ProfileCatalogCountCache()
        var scanCount = 0

        let total = cache.resolveIfNeeded(customCount: 4_820, songListCount: 1_500) {
            scanCount += 1
            return 999
        }
        #expect(total == 4_820)
        #expect(scanCount == 0)
        #expect(cache.value == nil)
        #expect(ProfileCatalogCountCache.resolve(customCount: 4_820, cachedFallback: 123) == 4_820)
    }

    @Test func catalogCountCacheSkipsEmptyCatalogAndCachesOneTimeFallback() {
        var cache = ProfileCatalogCountCache()
        var scanCount = 0

        let empty = cache.resolveIfNeeded(customCount: 0, songListCount: 0) {
            scanCount += 1
            return 10
        }
        #expect(empty == 0)
        #expect(scanCount == 0)

        // Even when fallback computes 0 (e.g. utage-only catalog), repeated evaluations must not re-scan.
        let firstZero = cache.resolveIfNeeded(customCount: 0, songListCount: 5) {
            scanCount += 1
            return 0
        }
        let secondZero = cache.resolveIfNeeded(customCount: 0, songListCount: 5) {
            scanCount += 1
            return 0
        }
        #expect(firstZero == 0)
        #expect(secondZero == 0)
        #expect(scanCount == 1)

        // When catalog size changes, recomputes once and caches the new total.
        let updated = cache.resolveIfNeeded(customCount: 0, songListCount: 12) {
            scanCount += 1
            return 42
        }
        #expect(updated == 42)
        #expect(scanCount == 2)
        #expect(ProfileCatalogCountCache.resolve(customCount: 0, cachedFallback: cache.value) == 42)

        // Once customCount arrives, clears fallback cache and stops scanning.
        let fromCustom = cache.resolveIfNeeded(customCount: 48, songListCount: 12) {
            scanCount += 1
            return 99
        }
        #expect(fromCustom == 48)
        #expect(scanCount == 2)
        #expect(cache.value == nil)
    }

    @Test @MainActor func previewPresenterUpdatesOnlySelectedItem() throws {
        let presenter = ProfilePreviewPresenter()
        #expect(presenter.item == nil)
        let url = try #require(URL(string: "https://example.com/plate.png"))
        let item = ProfilePreviewItem(title: "Plate", subtitle: "Area", url: url)
        presenter.show(item)
        #expect(presenter.item?.id == item.id)
        presenter.item = nil
        #expect(presenter.item == nil)
    }

    @Test @MainActor func imageSaverByURLHandlesNilLoadFailureSingleFlightAndSuccess() async throws {
        let gate = AsyncImageGate()
        var loadedURLs: [URL] = []
        var writeCount = 0
        var capturedCompletions: [(Error?) -> Void] = []
        var feedbacks: [ProfileToastEvent] = []
        var shouldReturnNil = false

        let saver = ProfileImageSaver(
            writeImage: { _, completion in
                writeCount += 1
                capturedCompletions.append(completion)
            },
            loadImage: { url in
                loadedURLs.append(url)
                await gate.wait()
                return shouldReturnNil ? nil : Self.sampleImage()
            },
            onFeedback: { event in
                feedbacks.append(event)
            }
        )

        // Empty URL fails immediately without starting a flight.
        saver.save(url: nil)
        #expect(saver.isSaving == false)
        #expect(loadedURLs.isEmpty)
        #expect(writeCount == 0)
        #expect(feedbacks.count == 1)
        #expect(feedbacks[0].isSuccess == false)

        // Start URL load -> enters isSaving immediately; re-entrant taps are ignored.
        let urlA = try #require(URL(string: "https://example.com/a.png"))
        let urlB = try #require(URL(string: "https://example.com/b.png"))
        saver.save(url: urlA)
        #expect(saver.isSaving)
        await gate.waitUntilEntered()
        #expect(loadedURLs == [urlA])

        saver.save(url: urlB)
        saver.save(url: nil)
        saver.save(Self.sampleImage())
        #expect(loadedURLs == [urlA])
        #expect(feedbacks.count == 1)

        // Complete download and write -> succeeds and releases single-flight lock.
        await gate.release()
        for _ in 0..<200 where capturedCompletions.isEmpty {
            try await Task.sleep(nanoseconds: 5_000_000)
        }
        try #require(capturedCompletions.count == 1)
        #expect(writeCount == 1)
        #expect(saver.isSaving)

        capturedCompletions[0](nil)
        #expect(saver.isSaving == false)
        #expect(feedbacks.count == 2)
        #expect(feedbacks[1].isSuccess)
        #expect(feedbacks[1].title == "已保存")

        // Download failure resets isSaving and emits failure feedback without writing.
        shouldReturnNil = true
        saver.save(url: urlB)
        #expect(saver.isSaving)
        await gate.waitUntilEntered()
        await gate.release()
        for _ in 0..<200 where saver.isSaving {
            try await Task.sleep(nanoseconds: 5_000_000)
        }
        #expect(writeCount == 1)
        #expect(feedbacks.count == 3)
        #expect(feedbacks[2].isSuccess == false)
    }

    @Test @MainActor func imageSaverByURLFetchesOriginalFromCoverImageStoreAfterThumbnail() async throws {
        let fixture = try ImageCacheFixture()
        let cache = BinaryImageCache(directory: fixture.cacheDirectory)
        let originalPNG = Self.pngData(width: 400, height: 200)
        let store = CoverImageStore(cache: cache) { _ in originalPNG }
        let url = try #require(URL(string: "https://example.com/gallery/banner.png"))

        // Populate downsampled thumbnail first (720/160 path); disk keeps original.
        let thumb = try #require(await store.thumbnail(for: url, maxPixelSize: 160))
        #expect(max(thumb.size.width * thumb.scale, thumb.size.height * thumb.scale) <= 160)

        var savedImage: UIImage?
        var feedbacks: [ProfileToastEvent] = []
        let saver = ProfileImageSaver(
            writeImage: { image, completion in
                savedImage = image
                completion(nil)
            },
            onFeedback: { feedbacks.append($0) }
        )

        saver.save(url: url, store: store)
        for _ in 0..<200 where saver.isSaving {
            try await Task.sleep(nanoseconds: 5_000_000)
        }

        let written = try #require(savedImage)
        #expect(written.size.width * written.scale == 400)
        #expect(written.size.height * written.scale == 200)
        #expect(feedbacks.last?.isSuccess == true)
    }
}

@Suite("Profile hero KPIs and nameplate")
struct ProfileHeroKPITests {
    private func maiInfo() -> UserMaimaiPlayerInfoEntry {
        UserMaimaiPlayerInfoEntry(
            timestamp: 1, nickname: "n", trophy: "", rating: 14_500, maxRating: 14_600, stars: 3_210,
            charUrl: "", gradeUrl: "", playCount: 912, stats: "")
    }

    private func chuInfo(lastPlayed: Int = 0) -> UserChunithmPlayerInfo {
        UserChunithmPlayerInfo(
            timestamp: 1, nickname: "n", level: "99", trophy: "", plate: "", dan: 0, ribbon: 0, rating: 16.25,
            maxRating: 16.4, rawOverpower: 68_420.5, percentOverpower: 91.2, lastPlayedDate: lastPlayed, friendCode: "",
            currentGold: 0, totalGold: 0, playCount: 1_234, charName: "", charUrl: "", charRank: "",
            charExp: 0, charIllust: "", ghostStatue: 0, silverStatue: 0, goldStatue: 0, rainbowStatue: 0)
    }

    @Test func nameplateAlignmentPerGame() {
        #expect(ProfileHomeLogic.nameplateAlignment(for: .maimai) == .trailing)
        #expect(ProfileHomeLogic.nameplateAlignment(for: .chunithm) == .leading)
    }

    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }

    private func ts(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Int {
        Int(calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!.timeIntervalSince1970)
    }

    private var now: Date {
        Date(timeIntervalSince1970: TimeInterval(ts(2026, 12, 7, 22, 0)))
    }

    @Test func lastPlayedFormatting() {
        func text(_ t: Int) -> String { ProfileHomeLogic.lastPlayedSubtitle(timestamp: t, now: now, calendar: calendar) }
        #expect(text(ts(2026, 12, 7, 21, 30)) == "上次游玩 今天 21:30")
        #expect(text(ts(2026, 12, 7, 0, 5)) == "上次游玩 今天 00:05")
        #expect(text(ts(2026, 12, 6, 23, 59)) == "上次游玩 昨天")
        #expect(text(ts(2026, 12, 3, 10, 0)) == "上次游玩 12/03")
        #expect(text(ts(2026, 1, 2)) == "上次游玩 01/02")
        #expect(text(ts(2025, 12, 3)) == "上次游玩 2025/12/03")
        #expect(text(ts(2026, 12, 8, 3, 0)) == "上次游玩 今天 03:00")
        #expect(text(0) == "—")
        #expect(text(-5) == "—")
    }

    @Test func maimaiKPIsWithInfoAndStats() {
        let kpis = ProfileHomeLogic.maimaiHeroKPIs(
            info: maiInfo(), playedCount: 800, catalogTotal: 1_000, showStats: true,
            lastPlayed: ts(2026, 12, 6, 12), now: now, calendar: calendar)
        #expect(kpis.map(\.label) == ["Rating", "总游玩谱面数", "游玩次数"])
        #expect(kpis.map(\.value) == ["14,500", "800", "912"])
        #expect(kpis.map(\.subtitle) == ["最高 14,600", "全曲库 1,000 谱", "上次游玩 昨天"])
    }

    @Test func maimaiKPIsWithoutInfo() {
        let kpis = ProfileHomeLogic.maimaiHeroKPIs(
            info: nil, playedCount: 800, catalogTotal: 1_000, showStats: true,
            lastPlayed: nil, now: now, calendar: calendar)
        #expect(kpis.map(\.label) == ["总游玩谱面数"])
    }

    @Test func maimaiKPIsHiddenWhenStatsOffAndNoRecent() {
        let kpis = ProfileHomeLogic.maimaiHeroKPIs(
            info: maiInfo(), playedCount: 0, catalogTotal: 0, showStats: false,
            lastPlayed: nil, now: now, calendar: calendar)
        #expect(kpis.map(\.label) == ["Rating", "游玩次数"])
        #expect(kpis.last?.subtitle == "—")
    }

    @Test func chunithmKPIsWithInfo() {
        let kpis = ProfileHomeLogic.chunithmHeroKPIs(
            info: chuInfo(lastPlayed: ts(2026, 12, 7, 21, 30)), playedCount: 700, catalogTotal: 900, showStats: true,
            now: now, calendar: calendar)
        #expect(kpis.map(\.label) == ["Rating", "OVERPOWER", "游玩次数"])
        #expect(kpis[1].value == "68420.50")
        #expect(kpis[1].subtitle == "91.20%")
        #expect(kpis[2].value == "1,234")
        #expect(kpis[2].subtitle == "上次游玩 今天 21:30")
    }

    @Test func chunithmKPIsWithoutInfo() {
        let on = ProfileHomeLogic.chunithmHeroKPIs(info: nil, playedCount: 700, catalogTotal: 900, showStats: true, now: now, calendar: calendar)
        #expect(on.map(\.label) == ["总游玩谱面数"])
        #expect(on[0].subtitle == ProfileHomeLogic.catalogSubtitle(total: 900))
        let off = ProfileHomeLogic.chunithmHeroKPIs(info: nil, playedCount: 0, catalogTotal: 0, showStats: false, now: now, calendar: calendar)
        #expect(off.isEmpty)
    }
}
