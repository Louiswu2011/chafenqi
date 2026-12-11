//
//  CFQNUser.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/5/4.
//

import FirebaseAnalytics
import FirebasePerformance
import Foundation
import OneSignal
import SwiftUI
import WidgetKit

@MainActor
class CFQNUser: ObservableObject {
    @Published var didLogin = false

    var iOSMajorVersion = Int(UIDevice.current.systemVersion.split(separator: ".")[0])!

    @AppStorage("JWT") var jwtToken = ""
    @AppStorage("widgetCustomization") var widgetCustom = Data()

    /// Subscription expiry (seconds) from the last successful commit; 0 when unknown or not premium.
    var cachedPremiumUntil: TimeInterval {
        get { cacheDefaults.double(forKey: "cachedPremiumUntil") }
        set { cacheDefaults.set(newValue, forKey: "cachedPremiumUntil") }
    }

    @AppStorage("settingsRecentLogEntryCount") var entryCount = "30"
    @AppStorage("settingsChunithmChartSource") var chunithmChartSource = 1
    @AppStorage("settingsCurrentMode") var currentMode = 0
    @AppStorage("settingsChunithmPricePerTrack") var chuPricePerTrack = ""
    @AppStorage("settingsMaimaiPricePerTrack") var maiPricePerTrack = ""
    @AppStorage("settingsHomeArrangement") var homeArrangement = "最近动态|Rating分析|出勤记录"
    @AppStorage("settingsHomeShowDaysSinceLastPlayed") var showDaysSinceLastPlayed = false
    @AppStorage("settingsHomeHideTeamEntry") var hideTeamEntry = false
    @AppStorage("settingsAutoRedirectToWeChat") var proxyAutoJump = false
    @AppStorage("settingsUseAlternativeUploadUrl") var useAlternativeUploadUrl = false
    @AppStorage("settingsShouldPromptDFishLinking") var proxyShouldPromptLinking = true
    @AppStorage("settingsShouldPromptExpiredToken") var proxyShouldPromptExpiring = true
    @AppStorage("settingsShouldPromptTooHighVersion") var proxyShouldPromptManualProxy = true
    @AppStorage("settingsShowRefreshButton") var shouldShowRefreshButton = false
    @AppStorage("settingsAutoCheckAppUpdate") var shouldAutoCheckAppUpdate = true
    @AppStorage("settingsAutoUpdateSongList") var shouldAutoUpdateSongList = true
    @AppStorage("settingsHomeNameplateTheme") var homeUseCurrentVersionTheme = true

    @Published var maimai = Maimai()
    @Published var chunithm = Chunithm()
    @Published var data = CFQPersistentData()
    @Published var remoteOptions = CFQRemoteOptions()

    var assertionFailedTried = false

    @AppStorage("CFQUsername") var username = ""
    @Published var userId = 0

    @Published var isPremium = false
    @Published var premiumUntil: TimeInterval = 0

    @Published var loadPrompt = ""

    struct Maimai: Codable {
        struct Custom: Codable {
            var pastSlice: UserMaimaiBestScores = []
            var currentSlice: UserMaimaiBestScores = []
            var pastRating = 0
            var currentRating = 0
            var rawRating = 0

            var rankCounter = [0, 0, 0, 0, 0, 0, 0]
            var statusCounter = [0, 0, 0, 0, 0]

            var recommended: [UserMaimaiRecentScoreEntry: String] = [:]
            
            var levelList: [String] = []
            var catalogChartCount: Int = 0

            var levelRecords = CFQMaimaiLevelRecords()
            var dayRecords: CFQMaimaiDayRecords = .init()

            var ratingRank = MaimaiRatingRank()
            var totalScoreRank = MaimaiTotalScoreRank()
            var totalPlayedRank = MaimaiTotalPlayedRank()
            var firstRank = MaimaiFirstRank()

            init() {}

            private enum CodingKeys: String, CodingKey {
                case pastSlice, currentSlice, pastRating, currentRating, rawRating
                case rankCounter, statusCounter, recommended, levelList, catalogChartCount
                case levelRecords, dayRecords
                case ratingRank, totalScoreRank, totalPlayedRank, firstRank
            }

            /// Lenient: caches written before `catalogChartCount` existed must still decode.
            init(from decoder: Decoder) throws {
                let c = try decoder.container(keyedBy: CodingKeys.self)
                pastSlice = try c.decodeIfPresent(UserMaimaiBestScores.self, forKey: .pastSlice) ?? []
                currentSlice = try c.decodeIfPresent(UserMaimaiBestScores.self, forKey: .currentSlice) ?? []
                pastRating = try c.decodeIfPresent(Int.self, forKey: .pastRating) ?? 0
                currentRating = try c.decodeIfPresent(Int.self, forKey: .currentRating) ?? 0
                rawRating = try c.decodeIfPresent(Int.self, forKey: .rawRating) ?? 0
                rankCounter = Self.normalizedCounter(
                    try c.decodeIfPresent([Int].self, forKey: .rankCounter),
                    expectedCount: 7
                )
                statusCounter = Self.normalizedCounter(
                    try c.decodeIfPresent([Int].self, forKey: .statusCounter),
                    expectedCount: 5
                )
                recommended = try c.decodeIfPresent([UserMaimaiRecentScoreEntry: String].self, forKey: .recommended) ?? [:]
                levelList = try c.decodeIfPresent([String].self, forKey: .levelList) ?? []
                catalogChartCount = try c.decodeIfPresent(Int.self, forKey: .catalogChartCount) ?? 0
                levelRecords = try c.decodeIfPresent(CFQMaimaiLevelRecords.self, forKey: .levelRecords) ?? CFQMaimaiLevelRecords()
                dayRecords = try c.decodeIfPresent(CFQMaimaiDayRecords.self, forKey: .dayRecords) ?? .init()
                ratingRank = try c.decodeIfPresent(MaimaiRatingRank.self, forKey: .ratingRank) ?? MaimaiRatingRank()
                totalScoreRank = try c.decodeIfPresent(MaimaiTotalScoreRank.self, forKey: .totalScoreRank) ?? MaimaiTotalScoreRank()
                totalPlayedRank = try c.decodeIfPresent(MaimaiTotalPlayedRank.self, forKey: .totalPlayedRank) ?? MaimaiTotalPlayedRank()
                firstRank = try c.decodeIfPresent(MaimaiFirstRank.self, forKey: .firstRank) ?? MaimaiFirstRank()
            }

            private static func normalizedCounter(_ raw: [Int]?, expectedCount: Int) -> [Int] {
                guard let raw else { return Array(repeating: 0, count: expectedCount) }
                if raw.count < expectedCount {
                    return raw + Array(repeating: 0, count: expectedCount - raw.count)
                }
                return Array(raw.prefix(expectedCount))
            }

            /// Picks the "recommended" recent entries (MAX/AP/FC/HS/RO/NR) out of the latest 30 plays.
            static func recommendations(from recent: UserMaimaiRecentScores) -> [UserMaimaiRecentScoreEntry: String] {
                var recommended: [UserMaimaiRecentScoreEntry: String] = [:]
                var r = Array(recent.prefix(30))
                if let max = r.first(where: { $0.judgeStatus == "applus" }) {
                    recommended[max] = "MAX"
                    r.removeAll { $0.timestamp == max.timestamp }
                }
                if let ap = r.first(where: { $0.judgeStatus == "ap" }) {
                    recommended[ap] = "AP"
                    r.removeAll { $0.timestamp == ap.timestamp }
                }
                if let fc = r.first(where: { $0.judgeStatus.hasPrefix("fc") || $0.syncStatus.hasPrefix("fs") }) {
                    recommended[fc] = "FC"
                    r.removeAll { $0.timestamp == fc.timestamp }
                }
                if let hs = r.max(by: { $0.achievements < $1.achievements }) {
                    recommended[hs] = "HS"
                }
                if let ro = r.max(by: { $0.timestamp < $1.timestamp }) {
                    recommended[ro] = "RO"
                }
                if let nr = r.filter({ $0.newRecord }).max(by: { $0.timestamp < $1.timestamp }) {
                    recommended[nr] = "NR"
                }
                return recommended
            }

            // MARK: Maimai Custom Init
            init(
                orig: UserMaimaiBestScores, recent: UserMaimaiRecentScores,
                infos: UserMaimaiPlayerInfos, list: [MaimaiSongData]
            ) {
                if !orig.isEmpty {
                    self.pastSlice = Array(
                        orig.filter { entry in
                            !(entry.associatedSong?.basicInfo.isNew ?? false)
                        }.sorted { $0.rating > $1.rating }.prefix(35)
                    )
                    self.currentSlice = Array(
                        orig.filter { entry in
                            entry.associatedSong?.basicInfo.isNew ?? false
                        }.sorted { $0.rating > $1.rating }.prefix(15)
                    )
                    self.pastRating = self.pastSlice.reduce(0) { $0 + $1.rating }
                    self.currentRating = self.currentSlice.reduce(0) { $0 + $1.rating }
                    self.rawRating = self.pastRating + self.currentRating
                }

                if !recent.isEmpty {
                    self.recommended = Self.recommendations(from: recent)
                    self.dayRecords = CFQMaimaiDayRecords(recents: recent, deltas: infos)
                }

                if !list.isEmpty {
                    let validKeys = CFQMaimaiLevelRecords.validChartKeys(from: list)
                    let filtered = CFQMaimaiLevelRecords.filteredBest(orig, validChartKeys: validKeys)
                    let counters = MaimaiScoreBuckets.counters(for: filtered)
                    self.rankCounter = counters.rank
                    self.statusCounter = counters.status
                    self.catalogChartCount = validKeys.count
                    self.levelRecords = CFQMaimaiLevelRecords(songs: list, best: filtered)
                    self.levelList = list.flatMap { entry in entry.level }.filter { !$0.isEmpty }.unique
                } else if !orig.isEmpty {
                    let counters = MaimaiScoreBuckets.counters(for: orig)
                    self.rankCounter = counters.rank
                    self.statusCounter = counters.status
                }

                print("[CFQNUser] Loaded maimai Custom Data.")
            }
        }

        var nickname = ""
        var info: UserMaimaiPlayerInfos = []
        var best: UserMaimaiBestScores = []
        var recent: UserMaimaiRecentScores = []
        var extra: UserMaimaiExtra = .empty
        var custom: Custom = Custom()
        var isNotEmpty: Bool = false

        enum CodingKeys: String, CodingKey {
            case nickname, info, best, recent, extra, custom, isNotEmpty
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            self.nickname = try container.decode(String.self, forKey: .nickname)
            self.info = try container.decode(UserMaimaiPlayerInfos.self, forKey: .info)
            self.best = try container.decode(UserMaimaiBestScores.self, forKey: .best)
            self.recent = try container.decode(UserMaimaiRecentScores.self, forKey: .recent)
            self.extra = try container.decode(UserMaimaiExtra.self, forKey: .extra)
            self.custom = try container.decodeIfPresent(Custom.self, forKey: .custom) ?? Custom()
            self.isNotEmpty = try container.decode(Bool.self, forKey: .isNotEmpty)
        }

        init(token: String) async throws {
            try await self.init(fetcher: CFQMaimaiServer(authToken: token))
        }

        init(fetcher server: some MaimaiDataFetching) async throws {
            do {

                async let info = try server.fetchUserInfo()
                async let best = try server.fetchBestEntries()
                async let recent = try server.fetchRecentEntries()

                self.info = try await info
                self.best = try await best
                self.recent = try await recent

                self.recent = self.recent.sorted {
                    $0.timestamp > $1.timestamp
                }
                isNotEmpty = true
            } catch CFQServerError.EntryNotFoundError {
                print("[CFQNUser] No maimai data from server.")
            }
            do {
                self.extra = try await server.fetchExtraEntry()
            } catch CFQServerError.UserNotPremiumError {
                self.extra = .empty
                print("[CFQNUser] User is not premium, skipping maimai deltas/extras.")
            } catch {
                self.extra = .empty
                print(error)
                print(
                    "[CFQNUser] User is premium but maimai delta/extra info is missing, skipping..."
                )
            }
        }

        init() {}
    }

    struct Chunithm: Codable {
        struct Custom: Codable {
            var b30: Double = 0.0
            var n20: Double = 0.0

            var recommended: [UserChunithmRecentScoreEntry: String] = [:]
            var genreList: [String] = []
            var versionList: [String] = []
            var levelList: [String] = []
            var catalogChartCount: Int = 0

            /// SSS+ / SSS / SS+ / SS / S+ / S / other, see `ChunithmScoreBuckets`.
            var rankCounter = [0, 0, 0, 0, 0, 0, 0]
            /// AJC / AJ / FC / Clear / 未通关.
            var statusCounter = [0, 0, 0, 0, 0]

            var levelRecords = CFQChunithmLevelRecords()
            var dayRecords: CFQChunithmDayRecords = .init()

            var ratingRank = ChunithmRatingRank()
            var totalScoreRank = ChunithmTotalScoreRank()
            var totalPlayedRank = ChunithmTotalPlayedRank()
            var firstRank = ChunithmFirstRank()

            init() {}

            private enum CodingKeys: String, CodingKey {
                case b30, n20, recommended, genreList, versionList, levelList, catalogChartCount
                case rankCounter, statusCounter
                case levelRecords, dayRecords
                case ratingRank, totalScoreRank, totalPlayedRank, firstRank
            }

            /// Lenient: caches written before `rankCounter`/`statusCounter`/`catalogChartCount` or 5-bucket status existed must still decode.
            init(from decoder: Decoder) throws {
                let c = try decoder.container(keyedBy: CodingKeys.self)
                b30 = try c.decodeIfPresent(Double.self, forKey: .b30) ?? 0
                n20 = try c.decodeIfPresent(Double.self, forKey: .n20) ?? 0
                recommended = try c.decodeIfPresent([UserChunithmRecentScoreEntry: String].self, forKey: .recommended) ?? [:]
                genreList = try c.decodeIfPresent([String].self, forKey: .genreList) ?? []
                versionList = try c.decodeIfPresent([String].self, forKey: .versionList) ?? []
                levelList = try c.decodeIfPresent([String].self, forKey: .levelList) ?? []
                catalogChartCount = try c.decodeIfPresent(Int.self, forKey: .catalogChartCount) ?? 0
                rankCounter = Self.normalizedCounter(
                    try c.decodeIfPresent([Int].self, forKey: .rankCounter),
                    expectedCount: 7
                )
                statusCounter = Self.normalizedCounter(
                    try c.decodeIfPresent([Int].self, forKey: .statusCounter),
                    expectedCount: 5
                )
                levelRecords = try c.decodeIfPresent(CFQChunithmLevelRecords.self, forKey: .levelRecords) ?? CFQChunithmLevelRecords()
                dayRecords = try c.decodeIfPresent(CFQChunithmDayRecords.self, forKey: .dayRecords) ?? .init()
                ratingRank = try c.decodeIfPresent(ChunithmRatingRank.self, forKey: .ratingRank) ?? ChunithmRatingRank()
                totalScoreRank = try c.decodeIfPresent(ChunithmTotalScoreRank.self, forKey: .totalScoreRank) ?? ChunithmTotalScoreRank()
                totalPlayedRank = try c.decodeIfPresent(ChunithmTotalPlayedRank.self, forKey: .totalPlayedRank) ?? ChunithmTotalPlayedRank()
                firstRank = try c.decodeIfPresent(ChunithmFirstRank.self, forKey: .firstRank) ?? ChunithmFirstRank()
            }

            private static func normalizedCounter(_ raw: [Int]?, expectedCount: Int) -> [Int] {
                guard let raw else { return Array(repeating: 0, count: expectedCount) }
                if raw.count < expectedCount {
                    return raw + Array(repeating: 0, count: expectedCount - raw.count)
                }
                return Array(raw.prefix(expectedCount))
            }

            /// Picks the "recommended" recent entries (MAX/AJ/FC/HS/RO/NR) out of the latest 30 plays.
            static func recommendations(from recent: UserChunithmRecentScores) -> [UserChunithmRecentScoreEntry: String] {
                var recommended: [UserChunithmRecentScoreEntry: String] = [:]
                var r = Array(recent.prefix(30))
                if let max = r.first(where: { $0.score == 1_010_000 }) {
                    recommended[max] = "MAX"
                    r.removeAll { $0.timestamp == max.timestamp }
                }
                if let ap = r.first(where: { $0.judgeStatus == "alljustice" }) {
                    recommended[ap] = "AJ"
                    r.removeAll { $0.timestamp == ap.timestamp }
                }
                if let fc = r.first(where: { $0.judgeStatus.contains("fullcombo") || $0.chainStatus.contains("fullchain") }) {
                    recommended[fc] = "FC"
                    r.removeAll { $0.timestamp == fc.timestamp }
                }
                if let hs = r.max(by: { $0.score < $1.score }) {
                    recommended[hs] = "HS"
                }
                if let ro = r.max(by: { $0.timestamp < $1.timestamp }) {
                    recommended[ro] = "RO"
                }
                if let nr = r.filter({ $0.newRecord }).max(by: { $0.timestamp < $1.timestamp }) {
                    recommended[nr] = "NR"
                }
                return recommended
            }

            // MARK: Chunithm Custom Init
            init(
                rating: UserChunithmRatingList, recent: UserChunithmRecentScores,
                best: UserChunithmBestScores, list: [ChunithmMusicData],
                delta: UserChunithmPlayerInfos
            ) {
                if !rating.best.isEmpty {
                    self.b30 = (rating.best.reduce(0.0) { $0 + $1.rating } / 30.0).cut(remainingDigits: 2)
                }
                if !rating.new.isEmpty {
                    self.n20 = (rating.new.reduce(0.0) { $0 + $1.rating } / 20.0).cut(remainingDigits: 2)
                }

                if !recent.isEmpty {
                    self.recommended = Self.recommendations(from: recent)
                    self.dayRecords = CFQChunithmDayRecords(recents: recent, deltas: delta)
                }

                if !list.isEmpty {
                    let validKeys = CFQChunithmLevelRecords.validChartKeys(from: list)
                    let filtered = CFQChunithmLevelRecords.filteredBest(best, validChartKeys: validKeys)
                    let counters = ChunithmScoreBuckets.counters(for: filtered)
                    self.rankCounter = counters.rank
                    self.statusCounter = counters.status
                    self.catalogChartCount = validKeys.count
                    self.levelRecords = CFQChunithmLevelRecords(songs: list, best: filtered)
                    self.genreList = list.map { entry in entry.genre }.unique
                    self.versionList = list.map { entry in entry.from }.unique
                    self.levelList = list
                        .flatMap { entry in
                            entry.charts.enumerated.map { chart in chart.level }
                        }
                        .unique
                        .filter { level in
                            !level.isEmpty
                        }
                        .sorted { a, b in
                            Double(a.replacingOccurrences(of: "+", with: ".5")) ?? 0.0 < Double(b.replacingOccurrences(of: "+", with: ".5")) ?? 0.0
                        }
                } else if !best.isEmpty {
                    let counters = ChunithmScoreBuckets.counters(for: best)
                    self.rankCounter = counters.rank
                    self.statusCounter = counters.status
                }

                print("[CFQNUser] Loaded chunithm Custom Data.")
            }
        }

        var nickname: String = ""
        var info: UserChunithmPlayerInfos = []
        var best: UserChunithmBestScores = []
        var recent: UserChunithmRecentScores = []
        var rating: UserChunithmRatingList = .empty
        var extra: UserChunithmExtra = .empty
        var isNotEmpty: Bool = false
        var custom: Custom = Custom()

        enum CodingKeys: String, CodingKey {
            case nickname, info, best, recent, rating, extra, isNotEmpty, custom
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            self.nickname = try container.decode(String.self, forKey: .nickname)
            self.info = try container.decode(UserChunithmPlayerInfos.self, forKey: .info)
            self.best = try container.decode(UserChunithmBestScores.self, forKey: .best)
            self.recent = try container.decode(UserChunithmRecentScores.self, forKey: .recent)
            self.rating = try container.decode(UserChunithmRatingList.self, forKey: .rating)
            self.extra = try container.decode(UserChunithmExtra.self, forKey: .extra)
            self.isNotEmpty = try container.decode(Bool.self, forKey: .isNotEmpty)
            self.custom = try container.decodeIfPresent(Custom.self, forKey: .custom) ?? Custom()
        }

        init(token: String) async throws {
            try await self.init(fetcher: CFQChunithmServer(authToken: token))
        }

        init(fetcher server: some ChunithmDataFetching) async throws {
            do {
                async let info = try server.fetchUserInfo()
                async let best = try server.fetchBestEntries()
                async let recent = try server.fetchRecentEntries()
                async let rating = try server.fetchRatingEntries()

                self.info = try await info
                self.best = try await best
                self.recent = try await recent
                self.rating = try await rating

                self.recent = self.recent.sorted {
                    $0.timestamp > $1.timestamp
                }

                hideWorldsEnd()

                isNotEmpty = true
            } catch CFQServerError.EntryNotFoundError {
                print("[CFQNUser] No chunithm game data from server.")
            }
            do {
                async let extra = try server.fetchExtraEntries()

                self.extra = try await extra
            } catch CFQServerError.UserNotPremiumError {
                print("[CFQNUser] User is not premium, skipping chunithm extras.")
            } catch {
                self.extra = .empty
                print(error)
                print(
                    "[CFQNUser] User is premium but chunithm delta/extra info is missing, skipping..."
                )
            }
        }

        init() {}

        mutating func hideWorldsEnd() {
            self.best.removeAll {
                $0.associatedSong?.charts.worldsend.enabled ?? false
            }
            self.recent.removeAll {
                $0.associatedSong?.charts.worldsend.enabled ?? false
            }
        }
    }

    init() {}

    // MARK: Session / request generations

    struct RequestTicket {
        let session: UUID
        let request: Int
        let token: String
        let username: String
    }

    /// Injectable network layer; tests replace it.
    var services: CFQNUserServices = LiveCFQNUserServices()
    /// Where credentials for the widget go.
    var sharedDefaults: UserDefaults = sharedContainer
    /// Legacy migration and small cache metadata use preferences. Snapshots live in Application Support.
    var cacheDefaults: UserDefaults = .standard
    var cacheDirectory = CFQLocalJSON.directory
    let songCatalogLoader = CFQPersistentData.Loader()

    var scoreCacheFile: URL { cacheDirectory.appendingPathComponent(CFQUserCache.fileName) }
    private var scoreCacheGeneration: String { cacheDefaults.string(forKey: CFQUserCache.generationKey) ?? "" }
    /// Loads the song list data on launch; tests replace it.
    var persistentDataLoader: (CFQNUser) async throws -> CFQPersistentData = { user in
        try await .loadFromCacheOrRefresh(user: user)
    }
    /// Downloads widget images; tests replace it.
    var imageLoader: @Sendable (URL) async throws -> Data = { url in
        try await URLSession.shared.data(from: url).0
    }

    /// Called on whichever thread runs `prepare`; tests use it to prove the heavy work is off the main thread.
    var prepareObserver: (@Sendable () -> Void)?

    private(set) var sessionID = UUID()
    private var latestRequest = 0

    /// Snapshots credentials and claims the newest request slot; older requests become stale.
    func beginRequest(username: String) -> RequestTicket {
        latestRequest += 1
        return RequestTicket(
            session: sessionID, request: latestRequest, token: jwtToken, username: username)
    }

    func isCurrent(_ ticket: RequestTicket) -> Bool {
        ticket.session == sessionID && ticket.request == latestRequest
    }

    func invalidateSession() {
        sessionID = UUID()
    }

    func fetchUserData(ticket: RequestTicket) async throws {
        let token = ticket.token
        let services = self.services
        let generation = scoreCacheGeneration
        publishLoadStatus("获取游戏与账号数据...")

        async let premiumTask = Self.fetchPremiumStatus(services: services, token: token)
        async let maimaiTask = services.fetchMaimai(token: token)
        async let chunithmTask = services.fetchChunithm(token: token)
        async let optionsTask = services.fetchRemoteOptions(token: token)
        async let userIdTask = services.fetchUserId(token: token)

        // Wait for both game payloads before touching current state, so any failure preserves what is on screen.
        let (newMaimai, newChunithm) = try await (maimaiTask, chunithmTask)
        print("[CFQNUser] Fetched User Data.")

        publishLoadStatus("关联歌曲信息...")
        let (maimai, chunithm) = await Self.prepareDetached(
            maimai: newMaimai, chunithm: newChunithm,
            songs: self.data.maimai.songlist, musics: self.data.chunithm.musics,
            username: ticket.username, observer: prepareObserver)

        publishLoadStatus("同步本地存储...")
        async let encodedTask = Self.encodeCaches(
            username: ticket.username, generation: generation, maimai: maimai, chunithm: chunithm)

        let (premium, premiumUntil) = try await premiumTask
        let options = await optionsTask
        let userId = await userIdTask ?? -1
        let encoded = await encodedTask

        try commit(
            ticket: ticket, maimai: maimai, chunithm: chunithm, encodedCaches: encoded,
            remoteOptions: options,
            userId: userId, isPremium: premium, premiumUntil: premiumUntil)
        publishLoadStatus("更新本地缓存...")
    }

    /// Applies a finished refresh. The only place where refreshed data reaches `self`, the App Group and the cache.
    func commit(
        ticket: RequestTicket, maimai: Maimai, chunithm: Chunithm, encodedCaches: Data?,
        remoteOptions: CFQRemoteOptions,
        userId: Int, isPremium: Bool, premiumUntil: TimeInterval
    ) throws {
        guard isCurrent(ticket) else { throw CFQNUserError.StaleRequest }

        self.maimai = maimai
        self.chunithm = chunithm
        self.remoteOptions = remoteOptions
        self.userId = userId
        self.isPremium = isPremium
        self.premiumUntil = premiumUntil
        self.cachedPremiumUntil = isPremium ? premiumUntil : 0

        sharedDefaults.set(ticket.token, forKey: "JWT")
        sharedDefaults.set(ticket.username, forKey: "currentUser")
        print("[CFQNUser] Set jwt token and username to \(ticket.username).")

        if let encodedCaches {
            do {
                try CFQLocalJSON.write(encodedCaches, to: scoreCacheFile)
                CFQUserCache.removeLegacyCache(from: cacheDefaults)
                print("[CFQNUser] Saved data to cache.")
            } catch {
                print("[CFQNUser] Failed to save score cache: \(error)")
            }
        }
    }

    /// Encodes the slimmed user caches off the main actor. Returns nil (and logs) on failure.
    nonisolated static func encodeCaches(
        username: String, generation: String, maimai: Maimai, chunithm: Chunithm
    ) async -> Data? {
        do {
            return try JSONEncoder().encode(CFQUserCache.Snapshot(
                username: username, generation: generation,
                maimai: .init(maimai), chunithm: .init(chunithm)))
        } catch {
            print("[CFQNUser] Failed to update cache: \(error.localizedDescription)")
            return nil
        }
    }

    /// Removes entries without a matching song and reports what was removed.
    nonisolated static func filterAssociated(maimai: inout Maimai, chunithm: inout Chunithm) -> [String] {
        let maiDeleted = maimai.best.filter {
            $0.associatedSong == nil
        }.map {
            $0.associatedSong?.title ?? ""
        }
        maimai.best = maimai.best.filter {
            $0.associatedSong != nil
        }
        maimai.recent = maimai.recent.filter {
            $0.associatedSong != nil
        }

        let chuDeleted = chunithm.best.filter {
            $0.associatedSong == nil
        }.map {
            String($0.musicId)
        }
        chunithm.best = chunithm.best.filter {
            $0.associatedSong != nil
        }
        chunithm.recent = chunithm.recent.filter {
            $0.associatedSong != nil
        }
        chunithm.rating = UserChunithmRatingList(
            best: chunithm.rating.best.filter {
                $0.associatedBestEntry?.associatedSong != nil
            },
            new: chunithm.rating.new.filter {
                $0.associatedBestEntry?.associatedSong != nil
            },
            candidate: chunithm.rating.candidate.filter {
                $0.associatedBestEntry?.associatedSong != nil
            })

        return (maiDeleted + chuDeleted).unique
    }

    func login(username: String, forceReload: Bool = false) async throws {
        let loginTrace = Performance.startTrace(name: "login")
        defer { loginTrace?.stop() }
        // Requests started before this login must not land on the new account.
        invalidateSession()
        if self.username != username {
            clearScoreCache(defaults: cacheDefaults)
            cachedPremiumUntil = 0
        }
        let ticket = beginRequest(username: username)
        publishLoadStatus("检查持久化数据...")
        let catalog = try await forceReload ? CFQPersistentData.forceRefresh(user: self) : persistentDataLoader(self)
        guard isCurrent(ticket) else { throw CFQNUserError.StaleRequest }
        self.data = catalog
        try await fetchUserData(ticket: ticket)
        guard isCurrent(ticket) else { throw CFQNUserError.StaleRequest }

        OneSignal.setExternalUserId(username)
        Analytics.setUserID(username)

        print("[CFQNUser] Saved game data cache.")
    }

    private func clearScoreCache(defaults: UserDefaults) {
        // Invalidate the old file even if a disk error prevents its removal.
        defaults.set(UUID().uuidString, forKey: CFQUserCache.generationKey)
        CFQUserCache.removeLegacyCache(from: defaults)
        do {
            try FileManager.default.removeItem(at: scoreCacheFile)
        } catch let error as CocoaError where error.code == .fileNoSuchFile {
        } catch {
            print("[CFQNUser] Failed to delete score cache: \(error)")
        }
    }

    /// Current account identity for session-scoped team state; nil when logged out.
    var teamAccountID: TeamAccountID? { TeamAccountID(userId: userId, token: jwtToken) }

    func logout(sharedDefaults: UserDefaults? = nil, cacheDefaults: UserDefaults? = nil) {
        // First step: in-flight refreshes must not commit after this point.
        invalidateSession()
        TeamApplicationTracker.shared.reset()
        let shared = sharedDefaults ?? self.sharedDefaults
        let cache = cacheDefaults ?? self.cacheDefaults
        clearScoreCache(defaults: cache)
        cache.set(0.0, forKey: "cachedPremiumUntil")
        self.jwtToken = ""
        self.username = ""
        self.userId = -1
        self.isPremium = false
        self.premiumUntil = 0
        self.maimai = Maimai()
        self.chunithm = Chunithm()
        self.remoteOptions = CFQRemoteOptions()
        shared.removeObject(forKey: "JWT")
        shared.removeObject(forKey: "currentUser")
        WidgetCenter.shared.reloadAllTimelines()
        withAnimation {
            self.didLogin = false
        }

        OneSignal.removeExternalUserId()
        Analytics.setUserID(nil)
    }

    /// Set while a background subscription re-check is pending; tests await it.
    private(set) var premiumRetryTask: Task<Void, Never>?

    private nonisolated static func fetchPremiumStatus(
        services: any CFQNUserServices, token: String
    ) async throws -> (premium: Bool, until: TimeInterval) {
        let premium = try await services.checkPremium(token: token)
        print("[CFQNUser] Acquired premium status: \(premium.description)")
        let until = premium ? try await services.premiumExpireTime(token: token) : 0
        return (premium, until)
    }

    /// Only an invalid token aborts; anything else (offline, timeout, 5xx) keeps the cached session.
    /// `inferred` tells the caller the subscription state was inferred, not confirmed.
    private nonisolated static func resolvePremium(
        token: String, services: any CFQNUserServices, cachedPremiumUntil: TimeInterval
    ) async throws -> (premium: Bool, until: TimeInterval, inferred: Bool) {
        do {
            let (premium, until) = try await fetchPremiumStatus(services: services, token: token)
            return (premium, until, false)
        } catch CFQServerError.InvalidTokenError {
            throw CFQServerError.InvalidTokenError
        } catch {
            let until = cachedPremiumUntil
            let premium = until >= Date().timeIntervalSince1970
            print("[CFQNUser] Cannot check premium (\(error)), using cached expiry \(until): \(premium)")
            return (premium, until, true)
        }
    }

    func loadFromCache() async throws {
        let start = Date().timeIntervalSince1970
        let ticket = beginRequest(username: self.username)
        let generation = scoreCacheGeneration
        let file = scoreCacheFile
        let legacyOwner = sharedDefaults.string(forKey: "currentUser") ?? ticket.username
        let usesLegacyCache = generation.isEmpty && legacyOwner == ticket.username
        let maiCacheData = usesLegacyCache ? cacheDefaults.data(forKey: CFQUserCache.maimaiLegacyKey) : nil
        let chuCacheData = usesLegacyCache ? cacheDefaults.data(forKey: CFQUserCache.chunithmLegacyKey) : nil
        let services = self.services
        let cachedUntil = self.cachedPremiumUntil

        publishLoadStatus("加载缓存与账号信息...")
        async let premiumTask = Self.resolvePremium(
            token: ticket.token, services: services, cachedPremiumUntil: cachedUntil)
        async let decodedTask = CFQUserCache.load(
            file: file, username: ticket.username, generation: generation,
            legacyMaimai: maiCacheData, legacyChunithm: chuCacheData)
        async let optionsTask = services.fetchRemoteOptions(token: ticket.token)
        async let userIdTask = services.fetchUserId(token: ticket.token)

        let loadedData = try await persistentDataLoader(self)
        let (premium, premiumUntil, inferred) = try await premiumTask
        guard isCurrent(ticket) else { throw CFQNUserError.StaleRequest }
        let (cachedMaimai, cachedChunithm, migration) = try await decodedTask
        guard isCurrent(ticket) else { throw CFQNUserError.StaleRequest }
        self.data = loadedData
        print("[CFQNUser] Loaded user cache.")

        publishLoadStatus("关联歌曲信息...")
        let (maimai, chunithm) = await Self.prepareDetached(
            maimai: cachedMaimai, chunithm: cachedChunithm,
            songs: loadedData.maimai.songlist, musics: loadedData.chunithm.musics,
            username: ticket.username, observer: prepareObserver)

        publishLoadStatus("同步用户设置...")
        let options = await optionsTask
        let userId = await userIdTask ?? -1

        try commit(
            ticket: ticket, maimai: maimai, chunithm: chunithm, encodedCaches: migration.data,
            remoteOptions: options,
            userId: userId, isPremium: premium, premiumUntil: premiumUntil)
        if case .alreadyOnDisk = migration {
            // A previous launch may have stopped between the atomic file write and this cleanup.
            CFQUserCache.removeLegacyCache(from: cacheDefaults)
        }
        if inferred {
            // Not awaited: the app must open from the cache even while the server is unreachable.
            premiumRetryTask = Task { await self.retryPremium(ticket: ticket) }
        }
        let end = Date().timeIntervalSince1970
        print("[CFQNUser] Loaded cache in \(end - start)s.")
    }

    /// One silent re-check of the subscription after an offline start.
    /// Reuses the ticket from `loadFromCache` so it never makes a user-triggered refresh stale; it only
    /// writes while that ticket is still current (no logout, re-login or newer refresh in between).
    func retryPremium(ticket: RequestTicket) async {
        guard let result = try? await Self.resolvePremium(
            token: ticket.token, services: services, cachedPremiumUntil: cachedPremiumUntil
        ), !result.inferred else { return }
        guard isCurrent(ticket) else { return }
        self.isPremium = result.premium
        self.premiumUntil = result.until
        self.cachedPremiumUntil = result.premium ? result.until : 0
        print("[CFQNUser] Premium status refreshed in background: \(result.premium)")
    }

    func refresh() async throws {
        let ticket = beginRequest(username: self.username)
        try await fetchUserData(ticket: ticket)
        print("[CFQNUser] Refreshed game data.")
    }

    // MARK: Post-Init
    /// Runs `prepare` on the global executor (a nonisolated async function never runs on the main actor).
    /// Only value types go in, so the main-actor `CFQPersistentData` never leaves its isolation.
    nonisolated static func prepareDetached(
        maimai: Maimai, chunithm: Chunithm, songs: [MaimaiSongData], musics: [ChunithmMusicData],
        username: String, skipCustomLoading: Bool = false, observer: (@Sendable () -> Void)? = nil
    ) async -> (Maimai, Chunithm) {
        observer?()
        return prepare(
            maimai: maimai, chunithm: chunithm, songs: songs, musics: musics,
            username: username, skipCustomLoading: skipCustomLoading)
    }

    /// Pure: associates songs, drops entries without a song and computes custom values, all on local copies.
    nonisolated static func prepare(
        maimai inMaimai: Maimai, chunithm inChunithm: Chunithm,
        songs: [MaimaiSongData], musics: [ChunithmMusicData],
        username: String, skipCustomLoading: Bool = false
    ) -> (Maimai, Chunithm) {
        var maimai = inMaimai
        var chunithm = inChunithm

        if !songs.isEmpty {
            if !maimai.best.isEmpty {
                maimai.best = CFQMaimai.assignAssociated(
                    songs: songs, bests: maimai.best)
            }
            if !maimai.recent.isEmpty {
                maimai.recent = CFQMaimai.assignAssociated(
                    songs: songs, recents: maimai.recent)
            }
        }
        if !musics.isEmpty {
            if !chunithm.best.isEmpty {
                chunithm.best = CFQChunithm.assignAssociated(
                    songs: musics, bests: chunithm.best)
            }
            if !chunithm.recent.isEmpty {
                chunithm.recent = CFQChunithm.assignAssociated(
                    songs: musics, recents: chunithm.recent)
            }
            if !chunithm.best.isEmpty {
                chunithm.rating = CFQChunithm.assignAssociated(
                    bests: chunithm.best, ratings: chunithm.rating)
            }
        }
        print("[CFQNUser] Assigned Associated Song Data.")

        let failed = filterAssociated(maimai: &maimai, chunithm: &chunithm)
        failed.forEach { deleted in
            print("[CFQNUser] Found deleted music: \(deleted)")
        }
        print("[CFQNUser] Association Assertion Passed.")

        if !skipCustomLoading {
            maimai.custom = Maimai.Custom(
                orig: maimai.best, recent: maimai.recent, infos: maimai.info,
                list: songs)
            chunithm.custom = Chunithm.Custom(
                rating: chunithm.rating, recent: chunithm.recent,
                best: chunithm.best, list: musics, delta: chunithm.info
            )
            if let lastInfo = maimai.info.last {
                maimai.nickname = lastInfo.nickname.transformingHalfwidthFullwidth()
            } else {
                maimai.nickname = username
            }
            if let lastInfo = chunithm.info.last {
                chunithm.nickname = lastInfo.nickname.transformingHalfwidthFullwidth()
            } else {
                chunithm.nickname = username
            }
            print("[CFQNUser] Calculated Custom Values.")
        }
        return (maimai, chunithm)
    }

    // MARK: Make Widget

    /// Everything the widget needs, copied at one point in time.
    struct WidgetSyncSnapshot {
        let session: UUID
        let username: String
        let isPremium: Bool
        let maimaiInfo: UserMaimaiPlayerInfoEntry?
        let chunithmInfo: UserChunithmPlayerInfo?
        let maiRecentOne: UserMaimaiRecentScoreEntry?
        let chuRecentOne: UserChunithmRecentScoreEntry?
        let customData: Data
    }

    func beginWidgetSync() -> WidgetSyncSnapshot {
        WidgetSyncSnapshot(
            session: sessionID,
            username: username,
            isPremium: isPremium,
            maimaiInfo: maimai.isNotEmpty ? maimai.info.last : nil,
            chunithmInfo: chunithm.isNotEmpty ? chunithm.info.last : nil,
            maiRecentOne: maimai.recent.first,
            chuRecentOne: chunithm.recent.first,
            customData: widgetCustom)
    }

    /// Builds widget data from the current account and saves it, unless the account changed meanwhile.
    func syncWidget(controller: WidgetDataController = .shared) async throws {
        let snapshot = beginWidgetSync()
        guard !snapshot.username.isEmpty else { return }
        let data = try await Self.makeWidgetData(snapshot: snapshot, imageLoader: imageLoader)
        guard sessionID == snapshot.session, !username.isEmpty else { return }
        try controller.save(data: data)
    }

    nonisolated static func makeWidgetData(
        snapshot: WidgetSyncSnapshot, imageLoader: @Sendable (URL) async throws -> Data
    ) async throws -> WidgetData {
        var maiCover = Data()
        var chuCover = Data()

        if let maiFirst = snapshot.maiRecentOne {
            do {
                maiCover = try await imageLoader(
                    MaimaiDataGrabber.getSongCoverUrl(
                        coverId: maiFirst.associatedSong?.coverId ?? 0))
            } catch {
                maiCover = Data()
            }
        }
        if let chuFirst = snapshot.chuRecentOne {
            do {
                chuCover = try await imageLoader(
                    ChunithmDataGrabber.getSongCoverUrl(
                        musicId: String(chuFirst.associatedSong?.musicID ?? 0)))
            } catch {
                chuCover = Data()
            }
        }

        print("[CFQNUser] Fetched recent images: \(maiCover.count), \(chuCover.count)")

        var data = WidgetData(
            username: snapshot.username,
            isPremium: snapshot.isPremium,
            maimaiInfo: snapshot.maimaiInfo,
            chunithmInfo: snapshot.chunithmInfo,
            maiRecentOne: snapshot.maiRecentOne,
            chuRecentOne: snapshot.chuRecentOne,
            chuCover: chuCover,
            maiCover: maiCover,
            custom: nil)

        if snapshot.isPremium {
            do {
                let custom = try JSONDecoder().decode(
                    WidgetData.Customization.self, from: snapshot.customData)
                data.custom = custom

                if let s = custom.chuCharUrl, let url = URL(string: s) {
                    data.chuChar = try await imageLoader(url)
                }
                if let s = custom.chuBgUrl, let url = URL(string: s) {
                    data.chuBg = try await imageLoader(url)
                }
                if let s = custom.maiCharUrl, let url = URL(string: s) {
                    data.maiChar = try await imageLoader(url)
                }
                if let s = custom.maiBgUrl, let url = URL(string: s) {
                    data.maiBg = try await imageLoader(url)
                }
            } catch {
                data.custom = nil
            }
        }

        return data
    }

    func publishLoadStatus(_ string: String) {
        loadPrompt = string
    }

    func testFishToken() async -> FishTokenStatus {
        guard !remoteOptions.fishToken.isEmpty else {
            return .unknown
        }

        do {
            let url = URL(string: "https://www.diving-fish.com/api/maimaidxprober/player/profile")!
            var request = URLRequest(url: url)

            request.httpMethod = "GET"
            request.setValue("jwt_token=\(remoteOptions.fishToken)", forHTTPHeaderField: "Cookie")
            request.setValue("application/json", forHTTPHeaderField: "Accept")

            let (_, response) = try await URLSession.shared.data(for: request)
            return FishTokenStatus(statusCode: (response as? HTTPURLResponse)?.statusCode)
        } catch {
            return .unknown
        }
    }
}

enum CFQNUserError: Error {
    case SavingError(cause: String, from: String)
    case LoadingError(cause: String, from: String)
    case AssociationError(in: [String])
    /// The request was superseded by a newer request, a login or a logout; its result must be dropped.
    case StaleRequest
}

extension CFQNUserError: CustomStringConvertible {
    var description: String {
        switch self {
        case .SavingError(let cause, let from):
            return from + cause
        case .LoadingError(let cause, let from):
            return from + cause
        case .AssociationError:
            return "关联歌曲出现错误"
        case .StaleRequest:
            return "请求已过期"
        }
    }
}

extension Int {
    mutating func toggle() {
        if self == 1 {
            self = 0
        } else if self == 0 {
            self = 1
        }
    }
}

let recommendWeights = [
    "MAX": 20,  // AP+ / AJC
    "AP": 10,
    "AJ": 10,
    "FC": 9,  // FC/FS/FC+/FS+/FDX
    "HS": 7,  // Highscore
    "NR": 8,  // New Record
    "RO": 5,  // Recent
]

let recommendPrompts = [
    "MAX": "理论值",
    "AP": "AP",
    "AJ": "AJ",
    "FC": "FC",
    "HS": "高分",
    "NR": "新纪录",
    "RO": "最近一首",
]

extension String {
    func transformingHalfwidthFullwidth() -> String {
        let str = NSMutableString(string: self)
        CFStringTransform(str, nil, kCFStringTransformFullwidthHalfwidth, false)
        return str as String
    }
}
