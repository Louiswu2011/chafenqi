//
//  LeaderboardRedesignTests.swift
//  chafenqiTests
//

import Foundation
import Testing
@testable import chafenqi

struct LeaderboardRedesignTests {

    // MARK: - 1. GlobalLeaderboardKind

    @Test func kindTitlesDifferByGameForTotalSegment() {
        let maimai = GlobalLeaderboardKind.allCases.map { $0.title(isMaimai: true) }
        let chunithm = GlobalLeaderboardKind.allCases.map { $0.title(isMaimai: false) }
        #expect(maimai == ["Rating", "总达成率", "游玩曲目", "榜一数"])
        #expect(chunithm == ["Rating", "总分", "游玩曲目", "榜一数"])
    }

    @Test func kindCaptionsAreRealtimeExceptFirst() {
        #expect(GlobalLeaderboardKind.rating.updateCaption == "实时更新")
        #expect(GlobalLeaderboardKind.total.updateCaption == "实时更新")
        #expect(GlobalLeaderboardKind.played.updateCaption == "实时更新")
        #expect(GlobalLeaderboardKind.first.updateCaption == "每小时更新")
    }

    @Test func kindUnitsFollowTable() {
        #expect(GlobalLeaderboardKind.rating.unit(isMaimai: true) == "")
        #expect(GlobalLeaderboardKind.rating.unit(isMaimai: false) == "")
        #expect(GlobalLeaderboardKind.total.unit(isMaimai: true) == "%")
        #expect(GlobalLeaderboardKind.total.unit(isMaimai: false) == "")
        #expect(GlobalLeaderboardKind.played.unit(isMaimai: true) == "首")
        #expect(GlobalLeaderboardKind.played.unit(isMaimai: false) == "首")
        #expect(GlobalLeaderboardKind.first.unit(isMaimai: true) == "首")
        #expect(GlobalLeaderboardKind.first.unit(isMaimai: false) == "首")
    }

    @Test func kindFormatsValuesPerGame() {
        #expect(GlobalLeaderboardKind.rating.formatted(16642, isMaimai: true) == "16,642")
        #expect(GlobalLeaderboardKind.total.formatted(182_416.3021, isMaimai: true) == "182,416.3021")
        #expect(GlobalLeaderboardKind.rating.formatted(17.857, isMaimai: false) == "17.86")
        #expect(GlobalLeaderboardKind.total.formatted(546_210_800, isMaimai: false) == "546,210,800")
        #expect(GlobalLeaderboardKind.played.formatted(1234, isMaimai: true) == "1,234")
        #expect(GlobalLeaderboardKind.first.formatted(5, isMaimai: false) == "5")
    }

    @Test func kindFromInitialTabClampsToValidRange() {
        #expect(GlobalLeaderboardKind(initialTab: 0) == .rating)
        #expect(GlobalLeaderboardKind(initialTab: 3) == .first)
        #expect(GlobalLeaderboardKind(initialTab: -4) == .rating)
        #expect(GlobalLeaderboardKind(initialTab: 9) == .first)
    }

    // MARK: - 2/3. Row mapping, ranks, display name

    @Test func displayNameFallsBackFromNicknameToUsernameToUid() {
        #expect(GlobalLeaderboardRow.displayName(nickname: "Nick", username: "user", uid: 7) == "Nick")
        #expect(GlobalLeaderboardRow.displayName(nickname: "", username: "user", uid: 7) == "user")
        #expect(GlobalLeaderboardRow.displayName(nickname: "", username: "", uid: 7) == "玩家 7")
        #expect(GlobalLeaderboardRow.displayName(nickname: "ＡＢＣ", username: "user", uid: 7) == "ABC")
    }

    @Test func rowsMapFromAllEightEntryTypes() {
        let maiRating = GlobalLeaderboardRow(entry: MaimaiRatingLeaderboardEntry(uid: 1, username: "u", nickname: "n", rating: 16642))
        #expect(maiRating.uid == 1)
        #expect(maiRating.displayName == "n")
        #expect(maiRating.value == 16642)
        #expect(maiRating.valueText == "16,642")

        let maiTotal = GlobalLeaderboardRow(entry: MaimaiTotalScoreLeaderboardEntry(uid: 2, username: "u", nickname: "", totalAchievements: 182_416.3021))
        #expect(maiTotal.displayName == "u")
        #expect(maiTotal.valueText == "182,416.3021")

        let maiPlayed = GlobalLeaderboardRow(entry: MaimaiTotalPlayedLeaderboardEntry(uid: 3, username: "u", nickname: "n", totalPlayed: 1200))
        #expect(maiPlayed.valueText == "1,200")
        let maiFirst = GlobalLeaderboardRow(entry: MaimaiFirstLeaderboardEntry(uid: 4, username: "u", nickname: "n", firstCount: 9))
        #expect(maiFirst.value == 9)

        let chuRating = GlobalLeaderboardRow(entry: ChunithmRatingLeaderboardEntry(uid: 5, username: "u", nickname: "n", rating: 17.857))
        #expect(chuRating.valueText == "17.86")
        let chuTotal = GlobalLeaderboardRow(entry: ChunithmTotalScoreLeaderboardEntry(uid: 6, username: "u", nickname: "n", totalScore: 1_000_000))
        #expect(chuTotal.valueText == "1,000,000")
        let chuPlayed = GlobalLeaderboardRow(entry: ChunithmTotalPlayedLeaderboardEntry(uid: 7, username: "u", nickname: "n", totalPlayed: 88))
        #expect(chuPlayed.valueText == "88")
        let chuFirst = GlobalLeaderboardRow(entry: ChunithmFirstLeaderboardEntry(uid: 8, username: "u", nickname: "n", firstCount: 3))
        #expect(chuFirst.valueText == "3")
    }

    @Test func ranksUseCompetitionRankingOverAllLoadedRows() {
        let rows = [100, 90, 90, 80].enumerated().map { index, value in
            GlobalLeaderboardRow(uid: index + 1, displayName: "p\(index)", value: Double(value), valueText: "\(value)", rank: 0)
        }
        #expect(GlobalLeaderboardRow.assigningRanks(to: rows).map(\.rank) == [1, 2, 2, 4])
    }

    // MARK: - 4. Paging

    @Test func pagingComputesNextRangeFromLoadedCount() {
        #expect(GlobalLeaderboardPaging.pageSize == 100)
        #expect(GlobalLeaderboardPaging.nextRange(loadedCount: 0) == 0...99)
        #expect(GlobalLeaderboardPaging.nextRange(loadedCount: 100) == 100...199)
        #expect(GlobalLeaderboardPaging.nextRange(loadedCount: 237) == 237...336)
    }

    @Test func pagingStopsWhenPageIsShort() {
        #expect(GlobalLeaderboardPaging.canLoadMore(lastPageCount: 100))
        #expect(!GlobalLeaderboardPaging.canLoadMore(lastPageCount: 99))
        #expect(!GlobalLeaderboardPaging.canLoadMore(lastPageCount: 0))
    }

    @Test func pagingMergeDeduplicatesByUidAndKeepsOrder() {
        func row(_ uid: Int, _ value: Double) -> GlobalLeaderboardRow {
            GlobalLeaderboardRow(uid: uid, displayName: "p\(uid)", value: value, valueText: "\(value)", rank: 0)
        }
        let merged = GlobalLeaderboardPaging.merge(existing: [row(1, 10), row(2, 9)], page: [row(2, 9), row(3, 8)])
        #expect(merged.map(\.uid) == [1, 2, 3])
        #expect(merged.map(\.rank) == [1, 2, 3])
    }

    // MARK: - 5. Server rank conversion

    @Test func serverRankIsZeroBasedAndHasEntryMatchesHome() {
        let first = GlobalLeaderboardServerRank(rank: 0, value: 16642)
        #expect(first.hasEntry)
        #expect(first.displayRank == 1)

        let none = GlobalLeaderboardServerRank(rank: 0, value: 0)
        #expect(!none.hasEntry)

        let rankedZeroValue = GlobalLeaderboardServerRank(rank: 5, value: 0)
        #expect(rankedZeroValue.hasEntry)
        #expect(rankedZeroValue.displayRank == 6)
    }

    @Test func serverRankBuildsFromRankStructs() {
        #expect(GlobalLeaderboardServerRank(source: MaimaiRatingRank(rating: 15000, rank: 36)).displayRank == 37)
        #expect(GlobalLeaderboardServerRank(source: ChunithmFirstRank(rank: 0, firstCount: 4)).value == 4)
        #expect(!GlobalLeaderboardServerRank(source: ChunithmTotalScoreRank()).hasEntry)
        #expect(GlobalLeaderboardServerRank(source: MaimaiTotalScoreRank(totalAchievements: 123.5, rank: 1)).value == 123.5)
    }

    // MARK: - 6. Self bar

    private static func sampleRows() -> [GlobalLeaderboardRow] {
        GlobalLeaderboardRow.assigningRanks(to: [
            GlobalLeaderboardRow(uid: 10, displayName: "A", value: 300, valueText: "300", rank: 0),
            GlobalLeaderboardRow(uid: 20, displayName: "B", value: 200, valueText: "200", rank: 0),
            GlobalLeaderboardRow(uid: 30, displayName: "C", value: 200, valueText: "200", rank: 0),
        ])
    }

    @Test func selfBarOnBoardUsesCompetitionRankFromRows() {
        let state = GlobalLeaderboardSelfBarState.resolve(
            rows: Self.sampleRows(), userId: 30,
            server: GlobalLeaderboardServerRank(rank: 2, value: 200), kind: .rating
        )
        #expect(state == .onBoard(rank: 2, value: 200, rowID: 30))
        #expect(state.isTappable)
        #expect(state.subtitle == nil)
        #expect(!state.showsUploadButton)
    }

    @Test func selfBarShowsCurrentFirstForTopRank() {
        let state = GlobalLeaderboardSelfBarState.resolve(
            rows: Self.sampleRows(), userId: 10,
            server: GlobalLeaderboardServerRank(rank: 0, value: 300), kind: .rating
        )
        #expect(state == .onBoard(rank: 1, value: 300, rowID: 10))
        #expect(state.subtitle == "当前第一")
    }

    @Test func selfBarOffBoardUsesServerRankAndLoadedCount() {
        let state = GlobalLeaderboardSelfBarState.resolve(
            rows: Self.sampleRows(), userId: 99,
            server: GlobalLeaderboardServerRank(rank: 36, value: 150), kind: .rating
        )
        #expect(state == .offBoard(rank: 37, value: 150, loadedCount: 3))
        #expect(!state.isTappable)
        #expect(state.subtitle == "未进入前 3 名")
    }

    @Test func selfBarUnrankedDiffersForFirstSegment() {
        let normal = GlobalLeaderboardSelfBarState.resolve(
            rows: Self.sampleRows(), userId: 99,
            server: GlobalLeaderboardServerRank(rank: 0, value: 0), kind: .played
        )
        #expect(normal == .unranked(kind: .played))
        #expect(normal.title == "暂无排名")
        #expect(normal.subtitle == "完成一次传分后自动加入排行榜")
        #expect(normal.showsUploadButton)
        #expect(!normal.isTappable)

        let first = GlobalLeaderboardSelfBarState.resolve(
            rows: Self.sampleRows(), userId: 99,
            server: GlobalLeaderboardServerRank(rank: 0, value: 0), kind: .first
        )
        #expect(first.title == "暂无榜一")
        #expect(first.subtitle == "在任一单曲排行榜拿到第一后计入")
        #expect(!first.showsUploadButton)
    }

    // MARK: - 7. Search

    @Test func searchIsCaseInsensitiveAndReportsRange() throws {
        let rows = [
            GlobalLeaderboardRow(uid: 1, displayName: "Alice", value: 3, valueText: "3", rank: 1),
            GlobalLeaderboardRow(uid: 2, displayName: "Bob", value: 2, valueText: "2", rank: 2),
            GlobalLeaderboardRow(uid: 3, displayName: "malice", value: 1, valueText: "1", rank: 3),
        ]
        let matches = GlobalLeaderboardSearch.filter(rows: rows, query: "ALI")
        #expect(matches.map(\.row.uid) == [1, 3])
        let range = try #require(matches[1].range)
        #expect(String(rows[2].displayName[range]) == "ali")
    }

    @Test func searchWithBlankQueryReturnsEverythingWithoutRanges() {
        let rows = [GlobalLeaderboardRow(uid: 1, displayName: "Alice", value: 3, valueText: "3", rank: 1)]
        for query in ["", "   "] {
            let matches = GlobalLeaderboardSearch.filter(rows: rows, query: query)
            #expect(matches.count == 1)
            #expect(matches[0].range == nil)
        }
    }

    @Test func searchKeepsServerRankOfMatchedRows() {
        let rows = [
            GlobalLeaderboardRow(uid: 1, displayName: "x", value: 3, valueText: "3", rank: 1),
            GlobalLeaderboardRow(uid: 2, displayName: "target", value: 2, valueText: "2", rank: 2),
        ]
        #expect(GlobalLeaderboardSearch.filter(rows: rows, query: "tar").first?.row.rank == 2)
    }

    // MARK: - 8. Board model (paging, failure, cancellation)

    private static func page(_ uids: Range<Int>) -> [GlobalLeaderboardRow] {
        uids.map { uid in
            GlobalLeaderboardRow(uid: uid, displayName: "p\(uid)", value: Double(1000 - uid), valueText: "\(1000 - uid)", rank: 0)
        }
    }

    private struct StubError: LocalizedError {
        var errorDescription: String? { "boom" }
    }

    @MainActor
    @Test func modelLoadsFirstPageThenAppendsNextPageUntilShortPage() async {
        var requested: [ClosedRange<Int>] = []
        let model = GlobalLeaderboardModel { _, range in
            requested.append(range)
            return range.lowerBound == 0 ? Self.page(0..<100) : Self.page(100..<130)
        }
        await model.loadFirstPage(.rating)
        guard case .ready(let first, let more, _) = model.state(for: .rating) else {
            Issue.record("expected ready state"); return
        }
        #expect(first.count == 100)
        #expect(more)

        await model.loadMore(.rating)
        guard case .ready(let all, let moreAfter, let loadingMore) = model.state(for: .rating) else {
            Issue.record("expected ready state"); return
        }
        #expect(all.count == 130)
        #expect(!moreAfter)
        #expect(!loadingMore)
        #expect(requested == [0...99, 100...199])
        #expect(all.last?.rank == 130)
    }

    @MainActor
    @Test func modelLoadMoreDropsRowsAlreadyLoaded() async {
        let model = GlobalLeaderboardModel { _, range in
            range.lowerBound == 0 ? Self.page(0..<100) : Self.page(95..<150)
        }
        await model.loadFirstPage(.rating)
        await model.loadMore(.rating)
        guard case .ready(let all, _, _) = model.state(for: .rating) else {
            Issue.record("expected ready state"); return
        }
        #expect(all.map(\.uid) == Array(0..<150))
    }

    @MainActor
    @Test func modelShowsFailureWithReasonAndRetrySucceeds() async {
        var shouldFail = true
        let model = GlobalLeaderboardModel { _, _ in
            if shouldFail { throw StubError() }
            return Self.page(0..<3)
        }
        await model.loadFirstPage(.total)
        #expect(model.state(for: .total) == .failed(message: "boom"))

        shouldFail = false
        await model.loadFirstPage(.total, force: true)
        #expect(model.state(for: .total).rows.count == 3)
    }

    @MainActor
    @Test func modelKeepsRowsWhenForcedRefreshFails() async {
        var shouldFail = false
        let model = GlobalLeaderboardModel { _, _ in
            if shouldFail { throw StubError() }
            return Self.page(0..<3)
        }
        await model.loadFirstPage(.played)
        shouldFail = true
        await model.loadFirstPage(.played, force: true)
        #expect(model.state(for: .played).rows.count == 3)
    }

    @MainActor
    @Test func modelPrefetchSkipsFailuresAndLeavesThemIdle() async {
        let model = GlobalLeaderboardModel { kind, _ in
            if kind == .total { throw StubError() }
            return Self.page(0..<2)
        }
        await model.prefetch(except: .rating)
        #expect(model.state(for: .rating) == .idle)
        #expect(model.state(for: .total) == .idle)
        #expect(model.state(for: .played).rows.count == 2)
        #expect(model.state(for: .first).rows.count == 2)
    }

    @MainActor
    @Test func modelLoadMoreKeepsRowsOnFailure() async {
        var calls = 0
        let model = GlobalLeaderboardModel { _, _ in
            calls += 1
            if calls > 1 { throw StubError() }
            return Self.page(0..<100)
        }
        await model.loadFirstPage(.first)
        await model.loadMore(.first)
        guard case .ready(let rows, let more, let loadingMore) = model.state(for: .first) else {
            Issue.record("expected ready state"); return
        }
        #expect(rows.count == 100)
        #expect(more)
        #expect(!loadingMore)
    }

    @Test func failureMessageMapsTimeoutAndFallsBackToDescription() {
        #expect(GlobalLeaderboardFailure.message(for: URLError(.timedOut)) == "网络请求超时")
        #expect(GlobalLeaderboardFailure.message(for: URLError(.notConnectedToInternet)) == "网络连接不可用")
        #expect(GlobalLeaderboardFailure.message(for: StubError()) == "boom")
    }

    // MARK: - 9. Card content resolution

    @Test func cardContentDistinguishesEmptyBoardFromEmptySearch() {
        let row = GlobalLeaderboardRow(uid: 1, displayName: "Alice", value: 3, valueText: "3", rank: 1)
        #expect(GlobalLeaderboardCardContent.resolve(rows: [], query: "") == .emptyBoard)
        #expect(GlobalLeaderboardCardContent.resolve(rows: [], query: "ali") == .emptyBoard)
        #expect(GlobalLeaderboardCardContent.resolve(rows: [row], query: "zzz") == .noSearchResult)
        #expect(GlobalLeaderboardCardContent.resolve(rows: [row], query: "ali") == .list)
        #expect(GlobalLeaderboardCardContent.resolve(rows: [row], query: "") == .list)
    }

    @Test func emptyBoardDescriptionDependsOnSegment() {
        #expect(GlobalLeaderboardKind.first.emptyBoardDescription == "还没有玩家取得单曲第一")
        #expect(GlobalLeaderboardKind.rating.emptyBoardDescription == "完成传分后即会出现在排行榜中")
        #expect(GlobalLeaderboardKind.played.emptyBoardDescription == "完成传分后即会出现在排行榜中")
    }
}
