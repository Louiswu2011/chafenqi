//
//  ProfileCollectionPageLogic.swift
//  chafenqi
//
//  Pure logic behind the ten redesigned collection sub pages (no SwiftUI views).
//

import Foundation
import CoreGraphics

// MARK: - Filter state shared by the list pages

/// Search text plus the chip selections of one list page. `reset()` is what "重置筛选" does.
struct ProfileListFilter: Equatable {
    enum EmptyResult: Equatable {
        case none
        case search(String)
        case resetFilter
    }

    var query = ""
    var area: String?
    var rarity: ProfileTrophyRarity?

    var trimmedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }
    var hasQuery: Bool { !trimmedQuery.isEmpty }
    var hasChipFilter: Bool { area != nil || rarity != nil }
    var hasBothQueryAndChipFilter: Bool { hasChipFilter && hasQuery }
    var isActive: Bool { hasChipFilter || hasQuery }

    /// What to show when the filtered list is empty: the system search state when only text is
    /// narrowing the list, otherwise a state with a reset button.
    var emptyResult: EmptyResult {
        if hasChipFilter { return .resetFilter }
        if hasQuery { return .search(trimmedQuery) }
        return .none
    }

    mutating func clearChipFilters() {
        area = nil
        rarity = nil
    }

    mutating func reset() {
        query = ""
        area = nil
        rarity = nil
    }
}

/// Search debounce policy shared by collection pages: empty/whitespace applies immediately, non-empty settles after 150ms.
enum ProfileDebouncedQuery {
    static let defaultDelayNanoseconds: UInt64 = 150_000_000

    static func shouldApplyImmediately(_ query: String) -> Bool {
        query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    @MainActor
    static func apply(
        rawQuery: String,
        delayNanoseconds: UInt64 = defaultDelayNanoseconds,
        commit: @MainActor (String) -> Void
    ) async {
        if shouldApplyImmediately(rawQuery) {
            commit(rawQuery)
            return
        }
        do {
            try await Task.sleep(nanoseconds: delayNanoseconds)
            guard !Task.isCancelled else { return }
            commit(rawQuery)
        } catch {
            // Cancelled when superseded by a newer keystroke.
        }
    }
}

// MARK: - Template A extras

extension ProfileTrophyLogic {
    struct Section {
        let rarity: ProfileTrophyRarity
        let items: [ProfileTrophyItem]
    }

    /// One section per rarity in sort order; empty rarities are skipped.
    static func sections(_ items: [ProfileTrophyItem], descending: Bool) -> [Section] {
        let order = descending ? ProfileTrophyRarity.filterOrder : ProfileTrophyRarity.filterOrder.reversed()
        return order.compactMap { rarity in
            let matching = items.filter { $0.rarity == rarity }
            return matching.isEmpty ? nil : Section(rarity: rarity, items: matching)
        }
    }

    static func sectionTitle(_ rarity: ProfileTrophyRarity, game: ProfileGame, count: Int) -> String {
        let name = (rarity == .rainbow && game == .maimai) ? "彩虹" : rarity.displayName(for: game)
        return "\(name)称号 · \(count) 个"
    }

    static func sortLabel(descending: Bool) -> String {
        descending ? "稀有度降序" : "稀有度升序"
    }

    static func copiedMessage(_ name: String) -> String {
        "已复制称号「\(name)」"
    }

    static func filtered(_ items: [ProfileTrophyItem], filter: ProfileListFilter) -> [ProfileTrophyItem] {
        filtered(items, rarity: filter.rarity, query: filter.query)
    }

    static func counts(_ items: [ProfileTrophyItem], query: String) -> (all: Int, byRarity: [ProfileTrophyRarity: Int]) {
        counts(filtered(items, rarity: nil, query: query))
    }

    static func isRarityChipDisabled(count: Int, isSelected: Bool) -> Bool {
        count == 0 && !isSelected
    }
}

// MARK: - I3 maimai partners

struct ProfileMaimaiPartnerItem: Identifiable, Equatable {
    let id: String
    let member: UserMaimaiCharacterEntry
}

enum ProfileMaimaiPartnerLogic {
    enum Sort: CaseIterable {
        case area
        case level

        var label: String { self == .area ? "按区域排序" : "按等级排序" }
    }

    static func items(_ list: [UserMaimaiCharacterEntry]) -> [ProfileMaimaiPartnerItem] {
        list.enumerated().map { index, member in
            ProfileMaimaiPartnerItem(
                id: ProfileCollectionLogic.stableID(name: member.name, url: member.url, qualifier: member.area, index: index),
                member: member
            )
        }
    }

    static func filtered(_ list: [UserMaimaiCharacterEntry], filter: ProfileListFilter) -> [UserMaimaiCharacterEntry] {
        ProfileGalleryLogic.filtered(list, filter: filter, area: \.area, fields: { [$0.name, $0.area] })
    }

    static func filtered(_ items: [ProfileMaimaiPartnerItem], filter: ProfileListFilter) -> [ProfileMaimaiPartnerItem] {
        ProfileGalleryLogic.filtered(items, filter: filter, area: { $0.member.area }, fields: { [$0.member.name, $0.member.area] })
    }

    static func sortedByLevel(_ list: [UserMaimaiCharacterEntry]) -> [UserMaimaiCharacterEntry] {
        ProfileCollectionLogic.sortedByLevel(list) { ProfileCollectionLogic.levelValue($0.level) }
    }

    static func sortedByLevel(_ items: [ProfileMaimaiPartnerItem]) -> [ProfileMaimaiPartnerItem] {
        ProfileCollectionLogic.sortedByLevel(items) { ProfileCollectionLogic.levelValue($0.member.level) }
    }

    static func areaSections(_ list: [UserMaimaiCharacterEntry]) -> [ProfileCollectionLogic.AreaGroup<UserMaimaiCharacterEntry>] {
        ProfileCollectionLogic.groupedByArea(list, area: \.area) { ProfileCollectionLogic.levelValue($0.level) }
    }

    static func areaSections(_ items: [ProfileMaimaiPartnerItem]) -> [ProfileCollectionLogic.AreaGroup<ProfileMaimaiPartnerItem>] {
        ProfileCollectionLogic.groupedByArea(items, area: { $0.member.area }) { ProfileCollectionLogic.levelValue($0.member.level) }
    }

    /// "已编入": the partner is part of the current party.
    static func isInParty(_ member: UserMaimaiCharacterEntry) -> Bool { member.current }

    static func areaHeader(area: String, count: Int) -> String { "\(area) · \(count) 名" }

    static func levelHeader(count: Int) -> String { "按等级降序 · 共 \(count) 名" }

    /// Area prefix is only repeated when the list is not grouped by area.
    static func rowDescription(area: String, description: String, showArea: Bool) -> String {
        guard showArea, !area.isEmpty else { return description }
        return description.isEmpty ? area : "\(area) · \(description)"
    }
}

// MARK: - I8 / I9 / I12 / I13 / I10 chunithm pages

struct ProfileChunithmCharacterItem: Identifiable, Equatable {
    let id: String
    let character: UserChunithmCharacterEntry
}

struct ProfileChunithmSkillItem: Identifiable, Equatable {
    let id: String
    let skill: UserChunithmSkillEntry
}

struct ProfileChunithmTicketItem: Identifiable, Equatable {
    let id: String
    let ticket: UserChunithmTicketEntry
}

struct ProfileChunithmMapIconItem: Identifiable, Equatable {
    let id: String
    let icon: UserChunithmMapIconEntry
}

enum ProfileChunithmListLogic {
    enum Sort: CaseIterable {
        case defaultOrder
        case level

        var label: String { self == .defaultOrder ? "默认排序" : "按等级排序" }
    }

    static func characterItems(_ list: [UserChunithmCharacterEntry]) -> [ProfileChunithmCharacterItem] {
        list.enumerated().map { index, character in
            ProfileChunithmCharacterItem(
                id: ProfileCollectionLogic.stableID(name: character.name, url: character.url, qualifier: character.rank, index: index),
                character: character
            )
        }
    }

    static func skillItems(_ list: [UserChunithmSkillEntry]) -> [ProfileChunithmSkillItem] {
        list.enumerated().map { index, skill in
            ProfileChunithmSkillItem(
                id: ProfileCollectionLogic.stableID(
                    name: skill.name,
                    url: skill.url,
                    qualifier: "\(skill.level)|\(skill.description)",
                    index: index
                ),
                skill: skill
            )
        }
    }

    static func ticketItems(_ list: [UserChunithmTicketEntry]) -> [ProfileChunithmTicketItem] {
        list.enumerated().map { index, ticket in
            ProfileChunithmTicketItem(
                id: ProfileCollectionLogic.stableID(name: ticket.name, url: ticket.url, qualifier: ticket.description, index: index),
                ticket: ticket
            )
        }
    }

    static func heldTicketItems(_ list: [UserChunithmTicketEntry]) -> [ProfileChunithmTicketItem] {
        ticketItems(list).filter { $0.ticket.count > 0 }
    }

    static func mapIconItems(_ list: [UserChunithmMapIconEntry]) -> [ProfileChunithmMapIconItem] {
        list.enumerated().map { index, icon in
            ProfileChunithmMapIconItem(
                id: ProfileCollectionLogic.stableID(name: icon.name, url: icon.url, index: index),
                icon: icon
            )
        }
    }

    static func sorted<T>(_ items: [T], sort: Sort, level: (T) -> Int) -> [T] {
        sort == .level ? ProfileCollectionLogic.sortedByLevel(items, level: level) : items
    }

    static func characterSortLevel(rank: String) -> Int {
        ProfileCollectionLogic.isMaxLevel(rank) ? Int.max : ProfileCollectionLogic.levelValue(rank)
    }

    static func characterLevel(rank: String) -> Int { characterSortLevel(rank: rank) }

    static func characterLevelText(rank: String) -> String {
        let trimmed = rank.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        return ProfileCollectionLogic.isMaxLevel(trimmed) ? "满级" : "LV \(trimmed)"
    }

    static func characterHeader(count: Int) -> String { "共 \(count) 名角色" }
    static func skillHeader(count: Int) -> String { "共 \(count) 个技能" }
    static func mapIconHeader(count: Int) -> String { "共 \(count) 个地图头像" }
    static func nameplateHeader(count: Int) -> String { "共 \(count) 个名牌版" }

    static func ticketHeader(_ tickets: [UserChunithmTicketEntry]) -> String {
        let summary = ProfileCollectionLogic.ticketSummary(tickets)
        return "共 \(summary.total) 张 · \(summary.kinds) 种功能票"
    }

    enum TicketLayout: Equatable { case sideBySide, stacked }

    static let ticketImageHeight: CGFloat = 56
    private static let ticketCountPillWidth: CGFloat = 70
    private static let ticketMinTextWidth: CGFloat = 150

    static func ticketImageWidth(aspectRatio: CGFloat?) -> CGFloat {
        ticketImageHeight * (aspectRatio ?? 1)
    }

    /// Side by side while the text column keeps at least ~150pt; otherwise the image goes above the text.
    static func ticketLayout(imageAspectRatio: CGFloat?, rowWidth: CGFloat) -> TicketLayout {
        guard let imageAspectRatio, rowWidth > 0 else { return .sideBySide }
        let textWidth = rowWidth - ticketImageWidth(aspectRatio: imageAspectRatio) - 12 - ticketCountPillWidth
        return textWidth < ticketMinTextWidth ? .stacked : .sideBySide
    }

    static func ticketCountText(_ count: Int) -> String {
        count > 0 ? "×\(count)" : "未持有"
    }

    static func isSkillDescriptionTruncated(description: String, fullHeight: CGFloat, constrainedHeight: CGFloat) -> Bool {
        let trimmed = description.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, constrainedHeight > 0 else { return false }
        return fullHeight > constrainedHeight + 1.0
    }

    /// Tapping an expanded row collapses it; tapping another row moves the expansion.
    static func toggledExpansion(current: String?, tapped: String) -> String? {
        current == tapped ? nil : tapped
    }

    static func mapIconMinTileWidth(isAccessibilitySize: Bool, isRegularWidth: Bool) -> CGFloat {
        if isAccessibilitySize { return 148 }
        return isRegularWidth ? 124 : 104
    }
}

// MARK: - Template C galleries

enum ProfileGalleryLogic {
    static let currentBadge = "当前装备"

    static func searchPrompt(category: String, hasDescription: Bool) -> String {
        hasDescription ? "搜索\(category)名称或获取方式" : "搜索\(category)名称"
    }

    static func caption(description: String, area: String) -> String? {
        if !description.isEmpty { return description }
        return area.isEmpty ? nil : area
    }

    static func header(category: String, count: Int) -> String { "共 \(count) 个\(category)" }

    static func showsAreaChips(areas: [String]) -> Bool { areas.count > 1 }

    static func filtered<T>(
        _ items: [T],
        filter: ProfileListFilter,
        area: (T) -> String,
        fields: (T) -> [String]
    ) -> [T] {
        let byArea = filter.area.map { selected in items.filter { area($0) == selected } } ?? items
        return ProfileCollectionLogic.search(byArea, query: filter.query, fields: fields)
    }
}
