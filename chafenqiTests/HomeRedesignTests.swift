//
//  HomeRedesignTests.swift
//  chafenqiTests
//

import Foundation
import SwiftUI
import Testing
@testable import chafenqi

struct HomeRedesignTests {

    // MARK: - Fixtures

    private static var shanghaiCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
        return calendar
    }

    private static func makeTimestamp(
        _ year: Int, _ month: Int, _ day: Int, _ hour: Int = 14, _ minute: Int = 32, _ second: Int = 0
    ) -> Int {
        let components = DateComponents(
            timeZone: shanghaiCalendar.timeZone,
            year: year, month: month, day: day,
            hour: hour, minute: minute, second: second
        )
        return Int(shanghaiCalendar.date(from: components)!.timeIntervalSince1970)
    }

    private static func makeMaiSong(
        musicId: Int = 101,
        title: String = "Test Mai Song",
        type: String = "DX",
        constants: [Double] = [4.0, 7.5, 11.8, 13.8, 14.6],
        level: [String] = ["4", "7+", "11+", "13+", "14+"],
        isNew: Bool = false
    ) -> MaimaiSongData {
        let basic = MaimaiSongData.MaimaiSongBasicInfo(
            title: title,
            artist: "Test Artist",
            genre: "POPS",
            bpm: 180,
            version: 24000,
            isNew: isNew
        )
        return MaimaiSongData(
            musicId: musicId,
            title: title,
            type: type,
            constants: constants,
            level: level,
            charts: [],
            coverId: musicId,
            basicInfo: basic
        )
    }

    private static func makeMaiRecent(
        timestamp: Int,
        musicId: Int = 101,
        difficulty: String = "Master",
        type: String = "DX",
        achievements: Double = 100.8421,
        newRecord: Bool = false,
        judgeStatus: String = "",
        syncStatus: String = "",
        song: MaimaiSongData? = nil
    ) -> UserMaimaiRecentScoreEntry {
        UserMaimaiRecentScoreEntry(
            timestamp: timestamp,
            musicId: musicId,
            difficulty: difficulty,
            type: type,
            achievements: achievements,
            newRecord: newRecord,
            dxScore: 0,
            judgeStatus: judgeStatus,
            syncStatus: syncStatus,
            noteTap: [],
            noteHold: [],
            noteSlide: [],
            noteTouch: [],
            noteBreak: [],
            maxCombo: "",
            maxSync: "",
            players: [],
            associatedSong: song
        )
    }

    private static func makeMaiBest(
        musicId: Int,
        levelIndex: Int = 3,
        type: String = "DX",
        achievements: Double = 100.8421,
        song: MaimaiSongData? = nil
    ) -> UserMaimaiBestScoreEntry {
        UserMaimaiBestScoreEntry(
            musicId: musicId,
            levelIndex: levelIndex,
            type: type,
            achievements: achievements,
            dxScore: 0,
            judgeStatus: "fc",
            syncStatus: "",
            lastModified: 0,
            associatedSong: song
        )
    }

    private static func makeChuSong(
        musicId: Int = 801,
        title: String = "Test Chu Song",
        masterConstant: Double = 14.8,
        ultimaConstant: Double = 15.0
    ) -> ChunithmMusicData {
        let c0 = ChunithmMusicData.Charts.Chart(enabled: true, constant: 4.0, level: "4", charter: "A")
        let c1 = ChunithmMusicData.Charts.Chart(enabled: true, constant: 8.5, level: "8+", charter: "B")
        let c2 = ChunithmMusicData.Charts.Chart(enabled: true, constant: 12.2, level: "12", charter: "C")
        let c3 = ChunithmMusicData.Charts.Chart(enabled: true, constant: masterConstant, level: "14+", charter: "D")
        let c4 = ChunithmMusicData.Charts.Chart(enabled: ultimaConstant > 0, constant: ultimaConstant, level: "15", charter: "E")
        let we = ChunithmMusicData.Charts.WEChart(enabled: false, constant: 0.0, level: "", charter: nil, wetype: nil, wediff: 0)
        return ChunithmMusicData(
            musicID: musicId,
            title: title,
            artist: "Chu Artist",
            genre: "ORIGINAL",
            bpm: 200,
            from: "NEW",
            charts: ChunithmMusicData.Charts(
                basic: c0, advanced: c1, expert: c2, master: c3, ultima: c4, worldsend: we
            )
        )
    }

    private static func makeChuRecent(
        timestamp: Int,
        musicId: Int = 801,
        difficulty: String = "Master",
        score: Int = 1_008_450,
        newRecord: Bool = false,
        judgeStatus: String = "",
        chainStatus: String = "",
        song: ChunithmMusicData? = nil
    ) -> UserChunithmRecentScoreEntry {
        UserChunithmRecentScoreEntry(
            timestamp: timestamp,
            musicId: musicId,
            difficulty: difficulty,
            score: score,
            newRecord: newRecord,
            judgeCritical: 0,
            judgeJustice: 0,
            judgeAttack: 0,
            judgeMiss: 0,
            noteTap: "",
            noteHold: "",
            noteSlide: "",
            noteAir: "",
            noteFlick: "",
            rankIndex: 0,
            clearStatus: "",
            judgeStatus: judgeStatus,
            chainStatus: chainStatus,
            associatedSong: song
        )
    }

    private static func makeChuRatingEntry(
        index: Int,
        musicId: Int = 801,
        score: Int = 1_009_380,
        levelIndex: Int = 3,
        song: ChunithmMusicData? = nil
    ) -> UserChunithmRatingListEntry {
        let best = UserChunithmBestScoreEntry(
            musicId: musicId,
            levelIndex: levelIndex,
            score: score,
            rankIndex: 12,
            clearStatus: "clear",
            judgeStatus: "alljustice",
            chainStatus: "",
            lastModified: 0,
            associatedSong: song
        )
        return UserChunithmRatingListEntry(
            index: index,
            musicId: musicId,
            score: score,
            levelIndex: levelIndex,
            associatedBestEntry: best
        )
    }

    private static func makeTeamBasic(id: Int, name: String = "星轨小队", points: Int = 100) -> TeamBasicInfo {
        TeamBasicInfo(
            id: id,
            displayName: name,
            nameLastModifiedAt: 0,
            teamCode: "CODE",
            leaderUserId: 1,
            style: "",
            remarks: "",
            promotable: false,
            lastMonthActivityPoints: 0,
            currentActivityPoints: points,
            courseName: "",
            courseTrack1: "",
            courseTrack2: "",
            courseTrack3: "",
            courseHealth: 0,
            coursePrimaryErrorPenalty: 0,
            courseSecondaryErrorPenalty: 0,
            courseTertiaryErrorPenalty: 0,
            courseLastModifiedAt: 0,
            pinnedMessageId: nil,
            createdAt: 0,
            lastActivityAt: 0
        )
    }

    private static func makeTeamMember(id: Int) -> TeamMember {
        TeamMember(
            id: id,
            userId: id,
            nickname: "M\(id)",
            avatar: "",
            trophy: "",
            rating: "15000",
            joinAt: 0,
            activityPoints: 10,
            playCount: 1,
            lastActivityAt: 0
        )
    }

    private static func makeMaiPlayerInfo(
        timestamp: Int,
        nickname: String = "Aoi_Lab",
        rating: Int = 15482,
        playCount: Int = 1284
    ) -> UserMaimaiPlayerInfoEntry {
        UserMaimaiPlayerInfoEntry(
            timestamp: timestamp,
            nickname: nickname,
            trophy: "",
            rating: rating,
            maxRating: rating,
            stars: 0,
            charUrl: "",
            gradeUrl: "",
            playCount: playCount,
            stats: ""
        )
    }

    private static func makeChuPlayerInfo(
        timestamp: Int,
        nickname: String = "Aoi_Lab",
        rating: Double = 16.48,
        rawOverpower: Double = 68420.5,
        playCount: Int = 100
    ) -> UserChunithmPlayerInfo {
        UserChunithmPlayerInfo(
            timestamp: timestamp,
            nickname: nickname,
            level: "1",
            trophy: "",
            plate: "",
            dan: 0,
            ribbon: 0,
            rating: rating,
            maxRating: rating,
            rawOverpower: rawOverpower,
            percentOverpower: 50.0,
            lastPlayedDate: 0,
            friendCode: "",
            currentGold: 0,
            totalGold: 0,
            playCount: playCount,
            charName: "",
            charUrl: "",
            charRank: "",
            charExp: 0,
            charIllust: "",
            ghostStatue: 0,
            silverStatue: 0,
            goldStatue: 0,
            rainbowStatue: 0
        )
    }

    // MARK: - 1. HomeNameplateStyle

    @Test(arguments: [
        (true, false, false),
        (true, true, false),
        (false, false, false),
        (false, true, false),
        (true, false, true),
        (true, true, true),
        (false, false, true),
        (false, true, true),
    ])
    func nameplateStyleMeetsContrastAndThemeParity(
        combo: (isMaimai: Bool, useVersionTheme: Bool, isDark: Bool)
    ) {
        let style = HomeNameplateStyle.resolve(
            isMaimai: combo.isMaimai,
            useVersionTheme: combo.useVersionTheme,
            isDark: combo.isDark
        )
        #expect(style.theme == SongGameTheme(isMaimai: combo.isMaimai))
        #expect(style.surfaceStops.count == 3)
        #expect(style.minimumPrimaryTextContrastRatio() >= 7.0)

        let byScheme = HomeNameplateStyle.resolve(
            isMaimai: combo.isMaimai,
            useVersionTheme: combo.useVersionTheme,
            colorScheme: combo.isDark ? .dark : .light
        )
        #expect(byScheme == style)
    }

    @Test func nameplateStyleExactTokensMatchPrototype() {
        let lightMaiClassic = HomeNameplateStyle.resolve(isMaimai: true, useVersionTheme: false, isDark: false)
        #expect(lightMaiClassic.ambientPrimary == HomeColorStop(red255: 58, green255: 134, blue255: 255, opacity: 0.32))
        #expect(lightMaiClassic.ambientSecondary == HomeColorStop(red255: 110, green255: 180, blue255: 255, opacity: 0.22))
        #expect(lightMaiClassic.surfaceStops.first?.color == HomeColorStop(red255: 235, green255: 246, blue255: 255, opacity: 0.96))
        #expect(lightMaiClassic.border == HomeColorStop(red255: 47, green255: 124, blue255: 246, opacity: 0.18))

        let lightMaiVersion = HomeNameplateStyle.resolve(isMaimai: true, useVersionTheme: true, isDark: false)
        #expect(lightMaiVersion.ambientPrimary == HomeColorStop(red255: 114, green255: 224, blue255: 212, opacity: 0.42))
        #expect(lightMaiVersion.surfaceStops.last?.color == HomeColorStop(red255: 214, green255: 247, blue255: 242, opacity: 0.96))
        #expect(lightMaiVersion.border == HomeColorStop(red255: 18, green255: 152, blue255: 140, opacity: 0.18))

        let lightChuClassic = HomeNameplateStyle.resolve(isMaimai: false, useVersionTheme: false, isDark: false)
        #expect(lightChuClassic.ambientPrimary == HomeColorStop(red255: 242, green255: 178, blue255: 34, opacity: 0.30))
        #expect(lightChuClassic.surfaceStops.first?.color == HomeColorStop(red255: 255, green255: 249, blue255: 230, opacity: 0.96))
        #expect(lightChuClassic.border == HomeColorStop(red255: 201, green255: 134, blue255: 0, opacity: 0.20))

        let lightChuVersion = HomeNameplateStyle.resolve(isMaimai: false, useVersionTheme: true, isDark: false)
        #expect(lightChuVersion.ambientPrimary == HomeColorStop(red255: 192, green255: 224, blue255: 249, opacity: 0.44))
        #expect(lightChuVersion.ambientSecondary == HomeColorStop(red255: 245, green255: 178, blue255: 225, opacity: 0.34))
        #expect(lightChuVersion.border == HomeColorStop(red255: 164, green255: 118, blue255: 206, opacity: 0.20))

        let darkMaiClassic = HomeNameplateStyle.resolve(isMaimai: true, useVersionTheme: false, isDark: true)
        #expect(darkMaiClassic.ambientPrimary == HomeColorStop(red255: 58, green255: 134, blue255: 255, opacity: 0.36))
        #expect(darkMaiClassic.surfaceStops.first?.color == HomeColorStop(red255: 28, green255: 42, blue255: 68, opacity: 0.96))
        #expect(darkMaiClassic.border == HomeColorStop(red255: 77, green255: 163, blue255: 255, opacity: 0.26))

        let darkMaiVersion = HomeNameplateStyle.resolve(isMaimai: true, useVersionTheme: true, isDark: true)
        #expect(darkMaiVersion.ambientPrimary == HomeColorStop(red255: 56, green255: 212, blue255: 198, opacity: 0.30))
        #expect(darkMaiVersion.surfaceStops.first?.color == HomeColorStop(red255: 20, green255: 48, blue255: 48, opacity: 0.96))

        let darkChuClassic = HomeNameplateStyle.resolve(isMaimai: false, useVersionTheme: false, isDark: true)
        #expect(darkChuClassic.ambientPrimary == HomeColorStop(red255: 245, green255: 184, blue255: 46, opacity: 0.30))
        #expect(darkChuClassic.surfaceStops.first?.color == HomeColorStop(red255: 54, green255: 42, blue255: 18, opacity: 0.96))
        #expect(darkChuClassic.border == HomeColorStop(red255: 245, green255: 184, blue255: 46, opacity: 0.26))

        let darkChuVersion = HomeNameplateStyle.resolve(isMaimai: false, useVersionTheme: true, isDark: true)
        #expect(darkChuVersion.ambientPrimary == HomeColorStop(red255: 132, green255: 182, blue255: 238, opacity: 0.28))
        #expect(darkChuVersion.ambientSecondary == HomeColorStop(red255: 224, green255: 134, blue255: 198, opacity: 0.24))
        #expect(darkChuVersion.border == HomeColorStop(red255: 224, green255: 158, blue255: 212, opacity: 0.26))
    }

    // MARK: - 2. HomeNameplateMetrics

    @Test func nameplateMetricsMaimaiFormatting() {
        let calendar = Self.shanghaiCalendar
        let now = Date(timeIntervalSince1970: TimeInterval(Self.makeTimestamp(2025, 12, 4, 15, 0)))
        let updated = Self.makeTimestamp(2025, 12, 4, 14, 32)

        let metrics = HomeNameplateMetrics.maimai(
            nickname: "Aoi_Lab",
            rawRating: 15482,
            pastRating: 10842,
            currentRating: 4640,
            playCount: 1284,
            updatedTimestamp: updated,
            isNotEmpty: true,
            now: now,
            calendar: calendar
        )

        #expect(metrics.isMaimai)
        #expect(metrics.gameLabel == "舞萌 DX")
        #expect(metrics.nickname == "Aoi_Lab")
        #expect(metrics.updatedAtText == "更新于 今天 14:32")
        #expect(metrics.totalRatingText == "15,482")
        #expect(metrics.isEmpty == false)
        #expect(metrics.kpis == [
            HomeNameplateKPI(title: "旧曲 B35", value: "10,842"),
            HomeNameplateKPI(title: "新曲 B15", value: "4,640"),
            HomeNameplateKPI(title: "游玩次数", value: "1,284"),
        ])
    }

    @Test func nameplateMetricsChunithmFormatting() {
        let calendar = Self.shanghaiCalendar
        let now = Date(timeIntervalSince1970: TimeInterval(Self.makeTimestamp(2025, 12, 4, 15, 0)))
        let updated = Self.makeTimestamp(2025, 12, 3, 20, 15)

        let metrics = HomeNameplateMetrics.chunithm(
            nickname: "Aoi_Lab",
            rating: 16.48,
            b30: 16.36,
            n20: 16.66,
            rawOverpower: 68420.5,
            updatedTimestamp: updated,
            isNotEmpty: true,
            now: now,
            calendar: calendar
        )

        #expect(metrics.isMaimai == false)
        #expect(metrics.gameLabel == "中二节奏")
        #expect(metrics.updatedAtText == "更新于 昨天 20:15")
        #expect(metrics.totalRatingText == "16.48")
        #expect(metrics.isEmpty == false)
        #expect(metrics.kpis == [
            HomeNameplateKPI(title: "Best 30", value: "16.36"),
            HomeNameplateKPI(title: "New 20", value: "16.66"),
            HomeNameplateKPI(title: "OVERPOWER", value: "68,420.50"),
        ])
    }

    @Test func nameplateMetricsEmptyStateReturnsEmDashes() {
        let maiEmpty = HomeNameplateMetrics.maimai(
            nickname: "",
            fallbackUsername: "aoi",
            rawRating: nil,
            pastRating: nil,
            currentRating: nil,
            playCount: nil,
            updatedTimestamp: nil,
            isNotEmpty: false
        )
        #expect(maiEmpty.nickname == "aoi")
        #expect(maiEmpty.updatedAtText == "尚未上传成绩")
        #expect(maiEmpty.totalRatingText == "—")
        #expect(maiEmpty.isEmpty)
        #expect(maiEmpty.kpis.map(\.value) == ["—", "—", "—"])

        let chuEmpty = HomeNameplateMetrics.chunithm(
            nickname: "   ",
            fallbackUsername: "",
            rating: nil,
            b30: nil,
            n20: nil,
            rawOverpower: nil,
            updatedTimestamp: 0,
            isNotEmpty: false
        )
        #expect(chuEmpty.nickname == "—")
        #expect(chuEmpty.updatedAtText == "尚未上传成绩")
        #expect(chuEmpty.totalRatingText == "—")
        #expect(chuEmpty.isEmpty)
        #expect(chuEmpty.kpis.map(\.value) == ["—", "—", "—"])
    }

    @MainActor
    @Test func nameplateMetricsFromUserPopulatesBothGames() {
        let calendar = Self.shanghaiCalendar
        let ts = Self.makeTimestamp(2025, 12, 4, 14, 32)
        let now = Date(timeIntervalSince1970: TimeInterval(ts + 600))

        let user = CFQNUser()
        user.username = "fallback_user"
        user.maimai.isNotEmpty = true
        user.maimai.nickname = "MaiPlayer"
        user.maimai.custom.rawRating = 15482
        user.maimai.custom.pastRating = 10842
        user.maimai.custom.currentRating = 4640
        user.maimai.info = [Self.makeMaiPlayerInfo(timestamp: ts, nickname: "MaiPlayer", rating: 15482, playCount: 1284)]

        user.chunithm.isNotEmpty = true
        user.chunithm.nickname = "ChuPlayer"
        user.chunithm.custom.b30 = 16.36
        user.chunithm.custom.n20 = 16.66
        user.chunithm.info = [Self.makeChuPlayerInfo(timestamp: ts, nickname: "ChuPlayer", rating: 16.48, rawOverpower: 68420.5)]

        let mai = HomeNameplateMetrics.from(user: user, isMaimai: true, now: now, calendar: calendar)
        #expect(mai.nickname == "MaiPlayer")
        #expect(mai.totalRatingText == "15,482")
        #expect(mai.kpis.map(\.value) == ["10,842", "4,640", "1,284"])

        let chu = HomeNameplateMetrics.from(user: user, isMaimai: false, now: now, calendar: calendar)
        #expect(chu.nickname == "ChuPlayer")
        #expect(chu.totalRatingText == "16.48")
        #expect(chu.kpis.map(\.value) == ["16.36", "16.66", "68,420.50"])
    }

    // MARK: - 3. HomeTeamSummary

    @Test func teamSummaryCoversLoadingNotJoinedRankedAndUnrankedStates() {
        let myTeamInfo = TeamInfo(
            info: Self.makeTeamBasic(id: 42, name: "星轨小队", points: 500),
            members: [Self.makeTeamMember(id: 1), Self.makeTeamMember(id: 2), Self.makeTeamMember(id: 3)],
            pendingMembers: [],
            activities: [],
            bulletinBoard: [],
            courseRecords: []
        )

        #expect(
            HomeTeamSummary.resolve(isLoading: true, current: myTeamInfo, teams: []) == .loading
        )

        #expect(
            HomeTeamSummary.resolve(isLoading: false, current: .empty, teams: [Self.makeTeamBasic(id: 1)]) == .notJoined
        )

        let whitespaceTeam = TeamInfo(
            info: Self.makeTeamBasic(id: 99, name: "   \n "),
            members: [],
            pendingMembers: [],
            activities: [],
            bulletinBoard: [],
            courseRecords: []
        )
        #expect(
            HomeTeamSummary.resolve(isLoading: false, current: whitespaceTeam, teams: []) == .notJoined
        )

        let firstRanked = HomeTeamSummary.resolve(
            isLoading: false,
            current: myTeamInfo,
            teams: [Self.makeTeamBasic(id: 42, name: "星轨小队", points: 200), Self.makeTeamBasic(id: 7, name: "其他队", points: 100)]
        )
        #expect(firstRanked == .joined(name: "星轨小队", subtitle: "本月排名 #1 · 3 名成员"))

        let secondRanked = HomeTeamSummary.resolve(
            isLoading: false,
            current: myTeamInfo,
            teams: [Self.makeTeamBasic(id: 7, name: "其他队", points: 200), Self.makeTeamBasic(id: 42, name: "星轨小队", points: 100)]
        )
        #expect(secondRanked == .joined(name: "星轨小队", subtitle: "本月排名 #2 · 3 名成员"))

        let missingFromLeaderboard = HomeTeamSummary.resolve(
            isLoading: false,
            current: myTeamInfo,
            teams: [Self.makeTeamBasic(id: 7, name: "其他队")]
        )
        #expect(missingFromLeaderboard == .joined(name: "星轨小队", subtitle: "3 名成员"))
    }

    @Test func teamSummaryIsUnavailableWhenLoadFailedAndNothingKnown() {
        #expect(
            HomeTeamSummary.resolve(isLoading: false, teamLoadFailed: true, current: .empty, teams: []) == .unavailable
        )
        // Loading wins, and a known same-game team is still shown despite a failed refresh.
        #expect(
            HomeTeamSummary.resolve(isLoading: true, teamLoadFailed: true, current: .empty, teams: []) == .loading
        )
        let known = TeamInfo(
            info: Self.makeTeamBasic(id: 42, name: "星轨小队"), members: [], pendingMembers: [],
            activities: [], bulletinBoard: [], courseRecords: [])
        #expect(
            HomeTeamSummary.resolve(isLoading: false, teamLoadFailed: true, current: known, teams: [])
                == .joined(name: "星轨小队", subtitle: "0 名成员")
        )
    }

    @MainActor
    @Test func teamSummaryResolveFromCFQTeamObservable() {
        let team = CFQTeam()
        team.isLoading = false
        team.current = TeamInfo(
            info: Self.makeTeamBasic(id: 10, name: "音游社"),
            members: [Self.makeTeamMember(id: 1)],
            pendingMembers: [],
            activities: [],
            bulletinBoard: [],
            courseRecords: []
        )
        team.list = [Self.makeTeamBasic(id: 10, name: "音游社")]
        #expect(HomeTeamSummary.resolve(team: team) == .joined(name: "音游社", subtitle: "本月排名 #1 · 1 名成员"))

        team.isLoading = true
        #expect(HomeTeamSummary.resolve(team: team) == .loading)
    }

    // MARK: - 4. HomeRecentCardLogic

    @Test func recentCardSortsByRecommendWeightsCapsAtThreeAndFormatsMaimai() throws {
        let calendar = Self.shanghaiCalendar
        let nowTs = Self.makeTimestamp(2025, 12, 4, 15, 0)
        let now = Date(timeIntervalSince1970: TimeInterval(nowTs))

        let dupDX = Self.makeMaiSong(musicId: 1001, title: "系ぎて", type: "DX")
        let dupSD = Self.makeMaiSong(musicId: 1002, title: "系ぎて", type: "SD")
        let uniqueDX = Self.makeMaiSong(musicId: 1003, title: "夜明けのシグナル", type: "DX")
        let otherSong = Self.makeMaiSong(musicId: 1004, title: "Sage", type: "SD")
        let songList = [dupDX, dupSD, uniqueDX, otherSong]

        let maxEntry = Self.makeMaiRecent(
            timestamp: nowTs - 1200, musicId: 1001, difficulty: "Re:Master", type: "DX",
            achievements: 100.8421, newRecord: true, judgeStatus: "applus", song: dupDX
        )
        let apEntry = Self.makeMaiRecent(
            timestamp: nowTs - 600, musicId: 1003, difficulty: "Master", type: "DX",
            achievements: 100.9640, newRecord: true, judgeStatus: "ap", song: uniqueDX
        )
        let fcEntry = Self.makeMaiRecent(
            timestamp: nowTs - 900, musicId: 1002, difficulty: "Expert", type: "SD",
            achievements: 99.5120, newRecord: false, judgeStatus: "fc", syncStatus: "fdx", song: dupSD
        )
        let nrEntry = Self.makeMaiRecent(
            timestamp: nowTs - 300, musicId: 1004, difficulty: "Master", type: "SD",
            achievements: 98.1200, newRecord: true, song: otherSong
        )
        let roEntry = Self.makeMaiRecent(
            timestamp: nowTs - 60, musicId: 9999, difficulty: "Basic", type: "DX",
            achievements: 95.0, song: nil
        )

        let recommended: [UserMaimaiRecentScoreEntry: String] = [
            roEntry: "RO",
            nrEntry: "NR",
            fcEntry: "FC",
            apEntry: "AP",
            maxEntry: "MAX",
        ]

        let items = HomeRecentCardLogic.maimaiItems(
            from: recommended,
            songList: songList,
            now: now,
            calendar: calendar
        )

        #expect(items.count == 3)
        #expect(items.map(\.promptCode) == ["MAX", "AP", "FC"])
        #expect(items.map(\.promptText) == ["理论值", "AP", "FC"])
        #expect(items.map(\.promptTone) == [.gold, .green, .green])

        let first = try #require(items.first)
        #expect(first.title == "系ぎて")
        #expect(first.showDuplicateDXBadge)
        #expect(first.difficultyShortText == "Re:M")
        #expect(first.scoreText == "100.8421%")
        #expect(first.gradeText == "SSS+")
        #expect(first.relativeTimeText == "今天 14:40")

        #expect(items[1].showDuplicateDXBadge == false)
        #expect(items[1].difficultyShortText == "MAS")
        #expect(items[2].showDuplicateDXBadge == false)
        #expect(items[2].difficultyShortText == "EXP")
        #expect(items[2].gradeText == "SS+")
    }

    @Test func recentCardFormatsChunithmAndMissingSongFallback() {
        let calendar = Self.shanghaiCalendar
        let nowTs = Self.makeTimestamp(2025, 12, 4, 15, 0)
        let now = Date(timeIntervalSince1970: TimeInterval(nowTs))

        let chuSong = Self.makeChuSong(musicId: 801, title: "Forsaken Tale")
        let nrEntry = Self.makeChuRecent(
            timestamp: nowTs - 18 * 60, musicId: 801, difficulty: "Ultima",
            score: 1_008_450, newRecord: true, judgeStatus: "fullcombo", song: chuSong
        )
        let hsEntry = Self.makeChuRecent(
            timestamp: nowTs - 86400, musicId: 802, difficulty: "Master",
            score: 1_006_920, newRecord: false, song: nil
        )
        let roEntry = Self.makeChuRecent(
            timestamp: nowTs - 3600, musicId: 803, difficulty: "WorldsEnd",
            score: 1_009_680, newRecord: false, song: nil
        )

        let items = HomeRecentCardLogic.chunithmItems(
            from: [roEntry: "RO", hsEntry: "HS", nrEntry: "NR"],
            now: now,
            calendar: calendar
        )

        #expect(items.map(\.promptCode) == ["NR", "HS", "RO"])
        #expect(items.map(\.promptTone) == [.gold, .tint, .tint])
        #expect(items[0].difficultyShortText == "ULT")
        #expect(items[0].scoreText == "1,008,450")
        #expect(items[0].gradeText == "SSS")
        #expect(items[0].showDuplicateDXBadge == false)

        #expect(items[1].title == "曲目 #802")
        #expect(items[1].difficultyShortText == "MAS")
        #expect(items[1].gradeText == "SS")
        #expect(items[1].relativeTimeText == "昨天 15:00")

        #expect(items[2].difficultyShortText == "WE")
        #expect(items[2].gradeText == "SSS+")

        let emptyItems = HomeRecentCardLogic.chunithmItems(from: [:], now: now, calendar: calendar)
        #expect(emptyItems.isEmpty)
        #expect(HomeRecentCardLogic.chunithmItems(from: [nrEntry: "NR"], maxCount: 0, now: now, calendar: calendar).isEmpty)
    }

    // MARK: - 5. HomeRatingSpectrumLogic

    private static func makeSpectrumItem(slice: HomeRatingSlice, rank: Int, ratingText: String) -> HomeRatingSpectrumItem {
        HomeRatingSpectrumItem(
            id: "\(slice.rawValue)-\(rank)", slice: slice, rank: rank, musicId: rank, title: "t",
            coverURL: nil, showDuplicateDXBadge: false, levelIndex: 3, difficultyShortText: "MAS",
            constantText: "14.0", scoreText: "", gradeText: "", ratingValue: Double(rank),
            ratingText: ratingText, maimaiSong: nil, chunithmSong: nil
        )
    }

    @Test func floorLabelsBothSlices() {
        let items = [
            Self.makeSpectrumItem(slice: .old, rank: 1, ratingText: "330"),
            Self.makeSpectrumItem(slice: .old, rank: 2, ratingText: "312"),
            Self.makeSpectrumItem(slice: .new, rank: 1, ratingText: "320"),
            Self.makeSpectrumItem(slice: .new, rank: 2, ratingText: "298"),
        ]
        let labels = HomeRatingSpectrumLogic.floorLabels(items: items)
        #expect(labels.old == "旧曲地板 312")
        #expect(labels.new == "新曲地板 298")
    }

    @Test func floorLabelsUsesHighestRankEvenWhenNotLast() {
        let items = [
            Self.makeSpectrumItem(slice: .old, rank: 1, ratingText: "330"),
            Self.makeSpectrumItem(slice: .old, rank: 3, ratingText: "301"),
            Self.makeSpectrumItem(slice: .old, rank: 2, ratingText: "312"),
            Self.makeSpectrumItem(slice: .new, rank: 2, ratingText: "299"),
            Self.makeSpectrumItem(slice: .new, rank: 1, ratingText: "320"),
        ]
        let labels = HomeRatingSpectrumLogic.floorLabels(items: items)
        #expect(labels.old == "旧曲地板 301")
        #expect(labels.new == "新曲地板 299")
    }

    @Test func floorLabelsOnlyOld() {
        let labels = HomeRatingSpectrumLogic.floorLabels(items: [Self.makeSpectrumItem(slice: .old, rank: 1, ratingText: "300")])
        #expect(labels.old == "旧曲地板 300")
        #expect(labels.new == nil)
    }

    @Test func floorLabelsOnlyNew() {
        let labels = HomeRatingSpectrumLogic.floorLabels(items: [Self.makeSpectrumItem(slice: .new, rank: 1, ratingText: "300")])
        #expect(labels.old == nil)
        #expect(labels.new == "新曲地板 300")
    }

    @Test func formatMonthSlashDay() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let date = cal.date(from: DateComponents(year: 2026, month: 12, day: 4, hour: 12))!
        #expect(HomeDeltaCardLogic.formatMonthSlashDay(date, calendar: cal) == "12/4")
    }

    @Test func ratingSpectrumBuildsMaimaiAndChunithmItemsAndDuplicateDXFlag() throws {
        let dupDX = Self.makeMaiSong(musicId: 201, title: "系ぎて", type: "DX", constants: [4, 7, 11, 13.8, 14.6], isNew: false)
        let dupSD = Self.makeMaiSong(musicId: 202, title: "系ぎて", type: "SD", constants: [4, 7, 11, 13.4, 14.0], isNew: false)
        let newDX = Self.makeMaiSong(musicId: 203, title: "宙天", type: "DX", constants: [4, 7, 11, 14.4, 0], isNew: true)

        let maiItems = HomeRatingSpectrumLogic.maimaiItems(
            pastSlice: [
                Self.makeMaiBest(musicId: 201, levelIndex: 4, type: "DX", achievements: 100.8421, song: dupDX),
                Self.makeMaiBest(musicId: 202, levelIndex: 3, type: "SD", achievements: 100.5120, song: dupSD),
            ],
            currentSlice: [
                Self.makeMaiBest(musicId: 203, levelIndex: 3, type: "DX", achievements: 100.7610, song: newDX),
            ],
            songList: [dupDX, dupSD, newDX]
        )

        #expect(maiItems.count == 3)
        #expect(maiItems.map(\.slice) == [.old, .old, .new])
        #expect(maiItems.map(\.rank) == [1, 2, 1])
        #expect(maiItems[0].showDuplicateDXBadge)
        #expect(maiItems[0].difficultyShortText == "Re:M")
        #expect(maiItems[0].constantText == "14.6")
        #expect(maiItems[1].showDuplicateDXBadge == false)
        #expect(maiItems[2].showDuplicateDXBadge == false)

        let chuSong = Self.makeChuSong(musicId: 801, title: "Forsaken Tale", masterConstant: 14.8, ultimaConstant: 15.0)
        let chuItems = HomeRatingSpectrumLogic.chunithmItems(
            best: [Self.makeChuRatingEntry(index: 0, musicId: 801, score: 1_009_000, levelIndex: 4, song: chuSong)],
            new: [Self.makeChuRatingEntry(index: 0, musicId: 801, score: 1_007_500, levelIndex: 3, song: chuSong)]
        )
        #expect(chuItems.count == 2)
        #expect(chuItems[0].slice == .old)
        #expect(chuItems[0].difficultyShortText == "ULT")
        #expect(chuItems[0].constantText == "15.0")
        #expect(chuItems[0].ratingText == "17.15")
        #expect(chuItems[1].slice == .new)
        #expect(chuItems[1].ratingText == "16.80")
    }

    @Test func ratingSpectrumBarHeightAndCoordinatesAreSafelyClamped() {
        #expect(abs(HomeRatingSpectrumLogic.normalizedBarHeight(value: 290, min: 290, max: 330) - 0.28) < 0.0001)
        #expect(abs(HomeRatingSpectrumLogic.normalizedBarHeight(value: 330, min: 290, max: 330) - 0.94) < 0.0001)
        #expect(abs(HomeRatingSpectrumLogic.normalizedBarHeight(value: 310, min: 290, max: 330) - 0.61) < 0.0001)
        #expect(abs(HomeRatingSpectrumLogic.normalizedBarHeight(value: 250, min: 290, max: 330) - 0.28) < 0.0001)
        #expect(abs(HomeRatingSpectrumLogic.normalizedBarHeight(value: 400, min: 290, max: 330) - 0.94) < 0.0001)
        // Uniform / degenerate bounds return stable 0.65 without dividing by zero.
        #expect(abs(HomeRatingSpectrumLogic.normalizedBarHeight(value: 300, min: 300, max: 300) - 0.65) < 0.0001)
        #expect(abs(HomeRatingSpectrumLogic.normalizedBarHeight(value: 300, min: 310, max: 300) - 0.65) < 0.0001)
        #expect(abs(HomeRatingSpectrumLogic.normalizedBarHeight(value: .nan, min: 0, max: 10) - 0.65) < 0.0001)

        #expect(HomeRatingSpectrumLogic.index(forRatio: -0.2, count: 50) == 0)
        #expect(HomeRatingSpectrumLogic.index(forRatio: 0.0, count: 50) == 0)
        #expect(HomeRatingSpectrumLogic.index(forRatio: 0.5, count: 50) == 25)
        #expect(HomeRatingSpectrumLogic.index(forRatio: 1.0, count: 50) == 49)
        #expect(HomeRatingSpectrumLogic.index(forRatio: 1.5, count: 50) == 49)
        #expect(HomeRatingSpectrumLogic.index(forRatio: .nan, count: 50) == 0)
        #expect(HomeRatingSpectrumLogic.index(forRatio: 0.5, count: 0) == 0)

        #expect(HomeRatingSpectrumLogic.sliceStartIndex(for: .old, oldCount: 35, newCount: 15) == 0)
        #expect(HomeRatingSpectrumLogic.sliceStartIndex(for: .new, oldCount: 35, newCount: 15) == 35)
        #expect(HomeRatingSpectrumLogic.sliceStartIndex(for: .new, oldCount: 35, newCount: 0) == nil)
        #expect(HomeRatingSpectrumLogic.sliceStartIndex(for: .old, oldCount: 0, newCount: 15) == nil)
        #expect(HomeRatingSpectrumLogic.sliceStartIndex(for: .new, oldCount: 0, newCount: 15) == 0)
    }

    @Test func ratingSpectrumSliceTitlesFormat() {
        #expect(HomeRatingSpectrumLogic.sliceTitle(for: .old, isMaimai: true) == "旧曲 B35")
        #expect(HomeRatingSpectrumLogic.sliceTitle(for: .new, isMaimai: true) == "新曲 B15")
        #expect(HomeRatingSpectrumLogic.sliceTitle(for: .old, isMaimai: false) == "Best 30")
        #expect(HomeRatingSpectrumLogic.sliceTitle(for: .new, isMaimai: false) == "New 20")

        #expect(HomeRatingSpectrumLogic.barColor(for: .old, isMaimai: true, colorScheme: .light) == SongGameTheme.maimai.primaryRGB(for: .light))
        #expect(HomeRatingSpectrumLogic.barColor(for: .old, isMaimai: false, colorScheme: .dark) == SongGameTheme.chunithm.primaryRGB(for: .dark))
        #expect(HomeRatingSpectrumLogic.barColor(for: .new, isMaimai: true, colorScheme: .light) == SongRGBColor(hex: 0x0FA3B1))
        #expect(HomeRatingSpectrumLogic.barColor(for: .new, isMaimai: false, colorScheme: .dark) == SongRGBColor(hex: 0xFF8A50))
    }

    // MARK: - 6. HomeDeltaCardLogic

    @Test func deltaCardSlicesLastSevenAscendingSelectsLastAndFormatsMaimai() throws {
        let calendar = Self.shanghaiCalendar
        var recents: [UserMaimaiRecentScoreEntry] = []
        var infos: [UserMaimaiPlayerInfoEntry] = []

        // Build 9 days (11/26 .. 12/04); expect only last 7 days (11/28 .. 12/04).
        for offset in 0..<9 {
            let day = 26 + offset
            let month = day <= 30 ? 11 : 12
            let actualDay = day <= 30 ? day : day - 30
            let startTs = Self.makeTimestamp(2025, month, actualDay, 14, 0)
            let endTs = startTs + (offset == 8 ? 6120 : 2880) // 1h 42m on last day, 48m otherwise
            recents.append(Self.makeMaiRecent(timestamp: startTs, achievements: 100.2820))
            recents.append(Self.makeMaiRecent(timestamp: endTs, achievements: 100.4820))
            let rating = switch offset {
            case 7: 15464 // -4 from 15468? Let's test + and - and flat
            case 8: 15482 // +18
            default: 15464 + (offset == 6 ? 4 : 0)
            }
            infos.append(Self.makeMaiPlayerInfo(timestamp: endTs, rating: rating, playCount: 100 + offset * 2))
        }

        let dayRecords = CFQMaimaiDayRecords(recents: recents, deltas: infos, calendar: calendar)
        let items = HomeDeltaCardLogic.maimaiItems(from: dayRecords, pricePerTrack: "2", calendar: calendar)

        #expect(items.count == 7)
        #expect(HomeDeltaCardLogic.defaultSelectedIndex(for: items) == 6)
        #expect(items.first?.dateText == "11月28日")

        let latest = try #require(items.last)
        #expect(latest.dateText == "12月4日")
        #expect(latest.shortDayText == "12/4")
        #expect(latest.deltaText == "+18")
        #expect(latest.deltaTrend == .up)
        #expect(latest.playCount == 2)
        #expect(latest.playCountText == "2 首")
        #expect(latest.durationText == "1h 42m")
        #expect(latest.averageScoreText == "100.3820%")
        #expect(latest.estimatedCostText == "¥4")

        let previous = items[5]
        #expect(previous.deltaText == "-4")
        #expect(previous.deltaTrend == .down)
        #expect(previous.durationText == "48m")
    }

    @Test func deltaCardFormatsChunithmDeltaDurationsAndCostEdgeCases() throws {
        let calendar = Self.shanghaiCalendar
        let d1 = Self.makeTimestamp(2025, 12, 1, 14, 0)
        let d2 = Self.makeTimestamp(2025, 12, 2, 14, 0)
        let d3 = Self.makeTimestamp(2025, 12, 4, 14, 0)

        let recents = [
            Self.makeChuRecent(timestamp: d1, score: 1_004_000),
            Self.makeChuRecent(timestamp: d2, score: 1_005_000),
            Self.makeChuRecent(timestamp: d2 + 30, score: 1_005_000), // <1m
            Self.makeChuRecent(timestamp: d3, score: 1_006_420),
            Self.makeChuRecent(timestamp: d3 + 4080, score: 1_006_420), // 1h 08m
        ]
        let infos = [
            Self.makeChuPlayerInfo(timestamp: d1, rating: 16.42),
            Self.makeChuPlayerInfo(timestamp: d2 + 30, rating: 16.42), // flat
            Self.makeChuPlayerInfo(timestamp: d3 + 4080, rating: 16.48), // +0.06
        ]

        let dayRecords = CFQChunithmDayRecords(recents: recents, deltas: infos, calendar: calendar)
        let items = HomeDeltaCardLogic.chunithmItems(from: dayRecords, pricePerTrack: "1.5", calendar: calendar)

        #expect(items.count == 3)
        // First day has no previous snapshot -> flat
        #expect(items[0].deltaText == "持平")
        #expect(items[0].deltaTrend == .flat)
        #expect(items[0].durationText == "<1m")
        #expect(items[0].estimatedCostText == "¥1.50")

        // Second day delta = 0.0 -> flat
        #expect(items[1].deltaText == "持平")
        #expect(items[1].durationText == "<1m")
        #expect(items[1].estimatedCostText == "¥3")

        // Third day delta = +0.06 -> up
        #expect(items[2].deltaText == "+0.06")
        #expect(items[2].deltaTrend == .up)
        #expect(items[2].durationText == "1h 08m")
        #expect(items[2].averageScoreText == "1,006,420")

        // Cost fallback when price is blank, invalid, or negative
        #expect(HomeDeltaCardLogic.formatEstimatedCost(playCount: 18, pricePerTrack: "") == "¥18")
        #expect(HomeDeltaCardLogic.formatEstimatedCost(playCount: 18, pricePerTrack: "abc") == "¥18")
        #expect(HomeDeltaCardLogic.formatEstimatedCost(playCount: 18, pricePerTrack: "-5") == "¥18")
        #expect(HomeDeltaCardLogic.formatEstimatedCost(playCount: 18, pricePerTrack: "nan") == "¥18")
        #expect(HomeDeltaCardLogic.formatEstimatedCost(playCount: 18, pricePerTrack: "1e20") == "¥18")
        #expect(HomeDeltaCardLogic.formatEstimatedCost(playCount: 37, pricePerTrack: "0.5") == "¥18.50")
        #expect(HomeDeltaCardLogic.formatEstimatedCost(playCount: 3, pricePerTrack: "1.1") == "¥3.30")
        #expect(HomeDeltaCardLogic.formatEstimatedCost(playCount: 5, pricePerTrack: "0") == "¥0")

        #expect(abs(HomeDeltaCardLogic.normalizedBarRatio(playCount: 1, maxPlayCount: 100) - (8.0 / 30.0)) < 0.0001)
        #expect(abs(HomeDeltaCardLogic.normalizedBarRatio(playCount: 15, maxPlayCount: 15) - 1.0) < 0.0001)
        #expect(abs(HomeDeltaCardLogic.normalizedBarRatio(playCount: 5, maxPlayCount: 0) - (8.0 / 30.0)) < 0.0001)

        #expect(HomeDeltaCardLogic.maimaiItems(from: CFQMaimaiDayRecords(), pricePerTrack: "").isEmpty)
        #expect(HomeDeltaCardLogic.defaultSelectedIndex(for: []) == 0)
    }

    // MARK: - 7. HomeLeaderboardCardLogic

    @Test func leaderboardCardBuildsMaimaiAndChunithmQuadrantsWithTabsAndEmptyBounds() {
        let mai = HomeLeaderboardCardLogic.maimaiItems(
            ratingRank: MaimaiRatingRank(uid: 1, username: "u", nickname: "n", rating: 15482, rank: 128),
            totalScoreRank: MaimaiTotalScoreRank(uid: 1, username: "u", nickname: "n", totalAchievements: 64812.4, rank: 342),
            totalPlayedRank: MaimaiTotalPlayedRank(uid: 1, username: "u", nickname: "n", totalPlayed: 642, rank: 97),
            firstRank: MaimaiFirstRank(rank: 15, firstCount: 3)
        )
        #expect(mai.map(\.initialTab) == [0, 1, 2, 3])
        #expect(mai.map(\.title) == ["Rating 排名", "总达成率", "游玩曲目数", "榜一取得数"])
        #expect(mai.map(\.rankText) == ["#129", "#343", "#98", "#16"])
        #expect(mai.map(\.valueText) == ["15,482", "64,812.40%", "642 首", "3 首"])

        let chu = HomeLeaderboardCardLogic.chunithmItems(
            ratingRank: ChunithmRatingRank(uid: 1, username: "u", nickname: "n", rating: 16.48, rank: 86),
            totalScoreRank: ChunithmTotalScoreRank(uid: 1, username: "u", nickname: "n", totalScore: 546_210_800, rank: 210),
            totalPlayedRank: ChunithmTotalPlayedRank(uid: 1, username: "u", nickname: "n", totalPlayed: 544, rank: 64),
            firstRank: ChunithmFirstRank(rank: 9, firstCount: 5)
        )
        #expect(chu.map(\.initialTab) == [0, 1, 2, 3])
        #expect(chu.map(\.title) == ["Rating 排名", "总分排名", "游玩曲目数", "榜一取得数"])
        #expect(chu.map(\.rankText) == ["#87", "#211", "#65", "#10"])
        #expect(chu.map(\.valueText) == ["16.48", "546,210,800", "544 首", "5 首"])

        let emptyMai = HomeLeaderboardCardLogic.maimaiItems(
            ratingRank: MaimaiRatingRank(),
            totalScoreRank: MaimaiTotalScoreRank(),
            totalPlayedRank: MaimaiTotalPlayedRank(),
            firstRank: MaimaiFirstRank(rank: -1, firstCount: 0)
        )
        #expect(emptyMai.map(\.rankText) == ["—", "—", "—", "—"])
        #expect(emptyMai.map(\.valueText) == ["—", "—", "—", "—"])
        #expect(emptyMai.allSatisfy { $0.hasEntry == false })

        let zeroFirstRanked = HomeLeaderboardCardLogic.chunithmItems(
            ratingRank: ChunithmRatingRank(rating: 15.0, rank: 1),
            totalScoreRank: ChunithmTotalScoreRank(totalScore: 1_000_000, rank: 1),
            totalPlayedRank: ChunithmTotalPlayedRank(totalPlayed: 1, rank: 1),
            firstRank: ChunithmFirstRank(rank: 100, firstCount: 0)
        )
        #expect(zeroFirstRanked[3].rankText == "#101")
        #expect(zeroFirstRanked[3].valueText == "0 首")
    }

    @Test func leaderboardCardTreatsServerRankAsZeroBased() {
        let mai = HomeLeaderboardCardLogic.maimaiItems(
            ratingRank: MaimaiRatingRank(rating: 16642, rank: 0),
            totalScoreRank: MaimaiTotalScoreRank(totalAchievements: 100, rank: 36),
            totalPlayedRank: MaimaiTotalPlayedRank(),
            firstRank: MaimaiFirstRank(rank: 0, firstCount: 0)
        )
        #expect(mai[0].rankText == "#1")
        #expect(mai[0].hasEntry)
        #expect(mai[1].rankText == "#37")
        #expect(mai[2].rankText == "—")
        #expect(!mai[2].hasEntry)
        #expect(mai[3].rankText == "—")

        let chu = HomeLeaderboardCardLogic.chunithmItems(
            ratingRank: ChunithmRatingRank(rating: 17.0, rank: 0),
            totalScoreRank: ChunithmTotalScoreRank(),
            totalPlayedRank: ChunithmTotalPlayedRank(),
            firstRank: ChunithmFirstRank(rank: 0, firstCount: 2)
        )
        #expect(chu[0].rankText == "#1")
        #expect(chu[3].rankText == "#1")
        #expect(chu[3].valueText == "2 首")
    }

    // MARK: - 8. HomeAttendanceReminderLogic

    @Test func attendanceReminderResolvesDaysAndMonthDayLabelAcrossBothGames() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
        let latestDate = calendar.date(from: DateComponents(year: 2026, month: 12, day: 4, hour: 15, minute: 0))!
        let olderDate = calendar.date(from: DateComponents(year: 2026, month: 11, day: 29, hour: 18, minute: 0))!
        let nowDate = calendar.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 16, minute: 0))!
        let latestTs = Int(latestDate.timeIntervalSince1970)
        let olderTs = Int(olderDate.timeIntervalSince1970)
        let nowTs = Int(nowDate.timeIntervalSince1970)

        let reminder = HomeAttendanceReminderLogic.resolve(
            maiLatest: olderTs,
            chuLatest: latestTs,
            now: nowTs,
            calendar: calendar
        )
        #expect(reminder == HomeAttendanceReminder(daysSinceLastPlayed: 3, lastPlayedDateText: "12月4日"))

        #expect(
            HomeAttendanceReminderLogic.resolve(
                maiLatest: nowTs - 3600,
                chuLatest: nil,
                now: nowTs,
                calendar: calendar
            ) == nil
        )
        #expect(
            HomeAttendanceReminderLogic.resolve(
                maiLatest: nil,
                chuLatest: nil,
                now: nowTs,
                calendar: calendar
            ) == nil
        )
        #expect(
            HomeAttendanceReminderLogic.resolve(
                maiLatest: 0,
                chuLatest: -10,
                now: nowTs,
                calendar: calendar
            ) == nil
        )
    }

    // MARK: - 9. HomeRefreshPillAnchorLayout

    @Test func refreshPillAnchorLayoutPositionsDirectlyBelowRefreshButtonWithFallback() {
        let iphoneContainer = CGRect(x: 0, y: 0, width: 393, height: 852)
        let iphoneRefreshButton = CGRect(x: 295, y: 62, width: 34, height: 34)

        let anchored = HomeRefreshPillAnchorLayout.resolve(
            buttonFrame: iphoneRefreshButton,
            containerFrame: iphoneContainer
        )
        #expect(anchored.isAnchored == true)
        #expect(anchored.topOffset == 102)
        #expect(anchored.trailingPadding == 36)

        // When button is very close to trailing edge, clamp trailing padding to 16pt minimum.
        let nearEdgeButton = CGRect(x: 345, y: 62, width: 34, height: 34)
        let clamped = HomeRefreshPillAnchorLayout.resolve(
            buttonFrame: nearEdgeButton,
            containerFrame: iphoneContainer
        )
        #expect(clamped.isAnchored == true)
        #expect(clamped.trailingPadding == 16)

        // When button frame has not been measured yet, fall back safely without anchoring into status bar.
        let fallback = HomeRefreshPillAnchorLayout.resolve(
            buttonFrame: .zero,
            containerFrame: iphoneContainer
        )
        #expect(fallback.isAnchored == false)
        #expect(fallback.topOffset == 6)
        #expect(fallback.trailingPadding == 16)
    }

    // MARK: - Ambient header follows scroll (G1)

    @Test func ambientHeaderIsPinnedToScreenTopAtRest() {
        // iPhone 17 Pro, home page at rest: content top 168 on screen, scroll-space minY 0.
        let layout = AmbientHeaderScroll.layout(baseHeight: 300, contentGlobalMinY: 168, contentScrollMinY: 0)
        #expect(layout.height == 300)
        #expect(168 + layout.offsetY == 0)
    }

    @Test func ambientHeaderStretchesAndStaysPinnedWhenPulledDown() {
        // Measured: pulled 150pt past rest, content top at 318 on screen.
        let pulled = AmbientHeaderScroll.layout(baseHeight: 300, contentGlobalMinY: 318, contentScrollMinY: 150)
        #expect(pulled.height == 450)
        #expect(318 + pulled.offsetY == 0)

        // Measured while refreshing on iOS 26: the large title grew, content top 288, scroll-space minY 60.
        let refreshing = AmbientHeaderScroll.layout(baseHeight: 300, contentGlobalMinY: 288, contentScrollMinY: 60)
        #expect(refreshing.height == 360)
        #expect(288 + refreshing.offsetY == 0)
    }

    @Test func ambientHeaderMovesWithContentWhenScrolledUp() {
        let layout = AmbientHeaderScroll.layout(baseHeight: 300, contentGlobalMinY: 128, contentScrollMinY: -40)
        #expect(layout.height == 300)
        #expect(128 + layout.offsetY == -40)
    }

    @Test func ambientHeaderLayoutIgnoresInvalidValues() {
        #expect(AmbientHeaderScroll.layout(baseHeight: 300, contentGlobalMinY: .nan, contentScrollMinY: 20)
            == AmbientHeaderScroll.Layout(height: 300, offsetY: 0))
        #expect(AmbientHeaderScroll.layout(baseHeight: 300, contentGlobalMinY: 100, contentScrollMinY: .infinity)
            == AmbientHeaderScroll.Layout(height: 300, offsetY: 0))
    }
}
