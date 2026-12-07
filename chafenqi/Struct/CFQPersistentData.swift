//
//  CFQPersistentData.swift
//  chafenqi
//

import Combine
import FirebasePerformance
import Foundation

@MainActor
class CFQPersistentData: ObservableObject {
    @Published var chunithm = Chunithm()
    @Published var maimai = Maimai()
    private(set) var maimaiVersion = ""
    private(set) var chunithmVersion = ""

    struct Chunithm {
        var musics: [ChunithmMusicData] = []
        var mapData = Data()
    }

    struct Maimai {
        var songlist: [MaimaiSongData] = []
        var versionList: [MaimaiVersionData] = []
        var genreList: [MaimaiGenreData] = []
        var levelList: [String] = []
    }

    enum Resource: String, CaseIterable, Sendable {
        case maimaiSongs = "loadedMaimaiSongs"
        case maimaiVersions = "loadedMaimaiVersions"
        case maimaiGenres = "loadedMaimaiGenres"
        case chunithmMusics = "loadedChunithmMusics"
    }

    struct Services: Sendable {
        let checkVersion: @Sendable (String) async -> String?
        let fetch: @Sendable (Resource) async throws -> Data

        static let live = Self(
            checkVersion: { await CFQStatsServer.checkSongListVersion(tag: $0) },
            fetch: { resource in
                switch resource {
                case .maimaiSongs: try await CFQMaimaiServer.fetchMusicData()
                case .maimaiVersions: try await CFQMaimaiServer.fetchVersionData()
                case .maimaiGenres: try await CFQMaimaiServer.fetchGenreData()
                case .chunithmMusics: try await CFQChunithmServer.fetchMusicData()
                }
            })
    }

    private struct Versions: Codable {
        let maimai: String
        let chunithm: String
    }

    private struct Snapshot: Codable {
        let versions: Versions
        let songs: [MaimaiSongData]
        let versionsList: [MaimaiVersionData]
        let genres: [MaimaiGenreData]
        let musics: [ChunithmMusicData]

        init(versions: Versions, resources: [Resource: Data]) throws {
            let decoder = JSONDecoder()
            self.versions = versions
            songs = try decoder.decode([MaimaiSongData].self, from: resources[.maimaiSongs] ?? Data())
            versionsList = try decoder.decode([MaimaiVersionData].self, from: resources[.maimaiVersions] ?? Data())
            genres = try decoder.decode([MaimaiGenreData].self, from: resources[.maimaiGenres] ?? Data())
            musics = try decoder.decode([ChunithmMusicData].self, from: resources[.chunithmMusics] ?? Data())
        }
    }

    private struct Prepared {
        let snapshot: Snapshot
        let levels: [String]
        let map: Data
        let encoded: Data?

        init(_ snapshot: Snapshot, shouldWrite: Bool) throws {
            guard !snapshot.songs.isEmpty, !snapshot.versionsList.isEmpty,
                  !snapshot.genres.isEmpty, !snapshot.musics.isEmpty else {
                throw URLError(.cannotDecodeContentData)
            }
            guard let mapURL = Bundle.main.url(forResource: "IdMap", withExtension: "json") else {
                throw CocoaError(.fileReadNoSuchFile)
            }
            self.snapshot = snapshot
            self.levels = CFQPersistentData.levelList(of: snapshot.songs)
            self.map = try Data(contentsOf: mapURL)
            self.encoded = shouldWrite ? try JSONEncoder().encode(snapshot) : nil
        }
    }

    static let fileName = "song-catalog.json"
    private static let maimaiVersionKey = "maimaiSongListVersion"
    private static let chunithmVersionKey = "chunithmSongListVersion"

    nonisolated static func levelList(of songlist: [MaimaiSongData]) -> [String] {
        songlist.filter { $0.basicInfo.genre != "宴会場" }.flatMap(\.level).unique.sorted { a, b in
            Double(a.replacingOccurrences(of: "+", with: ".5")) ?? 0.0 < Double(b.replacingOccurrences(of: "+", with: ".5")) ?? 0.0
        }
    }

    /// A `nil` remote version means the check failed: keep using a valid cache.
    nonisolated static func shouldRefresh(localVersion: String, remoteVersion: String?) -> Bool {
        guard let remoteVersion else { return false }
        return localVersion != remoteVersion
    }

    private static func publish(_ prepared: Prepared) -> CFQPersistentData {
        let data = CFQPersistentData()
        let snapshot = prepared.snapshot
        data.maimai = Maimai(
            songlist: snapshot.songs, versionList: snapshot.versionsList,
            genreList: snapshot.genres, levelList: prepared.levels)
        data.chunithm = Chunithm(musics: snapshot.musics, mapData: prepared.map)
        data.maimaiVersion = snapshot.versions.maimai
        data.chunithmVersion = snapshot.versions.chunithm
        return data
    }

    private nonisolated static func readCache(
        file: URL, legacy: [Resource: Data], versions: Versions
    ) async -> Prepared? {
        do {
            let snapshot = try JSONDecoder().decode(Snapshot.self, from: Data(contentsOf: file))
            return try Prepared(snapshot, shouldWrite: false)
        } catch {
            if (error as? CocoaError)?.code != .fileReadNoSuchFile {
                print("[CFQPersistentData] Cannot read cached snapshot: \(error)")
            }
        }
        guard legacy.count == Resource.allCases.count else { return nil }
        do {
            return try Prepared(Snapshot(versions: versions, resources: legacy), shouldWrite: true)
        } catch {
            print("[CFQPersistentData] Cannot migrate legacy song cache: \(error)")
            return nil
        }
    }

    private nonisolated static func download(services: Services, versions: Versions) async throws -> Prepared {
        async let songs = services.fetch(.maimaiSongs)
        async let versionsList = services.fetch(.maimaiVersions)
        async let genres = services.fetch(.maimaiGenres)
        async let musics = services.fetch(.chunithmMusics)
        let resources: [Resource: Data] = try await [
            .maimaiSongs: songs, .maimaiVersions: versionsList,
            .maimaiGenres: genres, .chunithmMusics: musics
        ]
        try Task.checkCancellation()
        return try Prepared(Snapshot(versions: versions, resources: resources), shouldWrite: true)
    }

    private static func persist(_ prepared: Prepared, file: URL, defaults: UserDefaults) throws {
        if let encoded = prepared.encoded {
            try CFQLocalJSON.write(encoded, to: file)
            recordSongListUpdate(defaults: defaults)
        }
        Resource.allCases.forEach { defaults.removeObject(forKey: $0.rawValue) }
        defaults.removeObject(forKey: maimaiVersionKey)
        defaults.removeObject(forKey: chunithmVersionKey)
        defaults.removeObject(forKey: "chartIDMap")
    }

    private static func useCache(_ prepared: Prepared, file: URL, defaults: UserDefaults) -> CFQPersistentData {
        // The old data is usable even if migration cannot be saved on this launch.
        do {
            try persist(prepared, file: file, defaults: defaults)
        } catch {
            print("[CFQPersistentData] Cannot save the migrated cache: \(error)")
        }
        return publish(prepared)
    }

    private nonisolated static func checkVersions(services: Services, enabled: Bool) async -> (String?, String?) {
        guard enabled else { return (nil, nil) }
        async let maimai = services.checkVersion("maimai_song_list")
        async let chunithm = services.checkVersion("chunithm_song_list")
        return await (maimai, chunithm)
    }

    private struct Outcome {
        let data: CFQPersistentData
        var forceError: Error?
    }

    private static func load(
        file: URL, defaults: UserDefaults, services: Services, autoUpdate: Bool, force: Bool
    ) async throws -> Outcome {
        let trace = Performance.startTrace(name: "update_persistent_data")
        defer { trace?.stop() }
        let legacy = Dictionary(uniqueKeysWithValues: Resource.allCases.compactMap { resource in
            defaults.data(forKey: resource.rawValue).map { (resource, $0) }
        })
        let legacyVersions = Versions(
            maimai: defaults.string(forKey: maimaiVersionKey) ?? "",
            chunithm: defaults.string(forKey: chunithmVersionKey) ?? "")
        async let cached = readCache(file: file, legacy: legacy, versions: legacyVersions)
        async let versions = checkVersions(services: services, enabled: autoUpdate || force)
        let (latestMai, latestChu) = await versions
        let local = await cached
        try Task.checkCancellation()

        if !force, let local,
           !shouldRefresh(localVersion: local.snapshot.versions.maimai, remoteVersion: latestMai),
           !shouldRefresh(localVersion: local.snapshot.versions.chunithm, remoteVersion: latestChu) {
            return Outcome(data: useCache(local, file: file, defaults: defaults))
        }

        do {
            let prepared = try await download(
                services: services, versions: Versions(maimai: latestMai ?? "", chunithm: latestChu ?? ""))
            try Task.checkCancellation()
            try persist(prepared, file: file, defaults: defaults)
            return Outcome(data: publish(prepared))
        } catch {
            try Task.checkCancellation()
            guard let local else { throw error }
            if force { return Outcome(data: publish(local), forceError: error) }
            print("[CFQPersistentData] Update failed (\(error)), falling back to cache.")
            return Outcome(data: useCache(local, file: file, defaults: defaults))
        }
    }

    /// A forced refresh supersedes a startup load. Callers of the earlier load receive the
    /// newer result, and the cancelled download cannot commit after the replacement.
    @MainActor
    final class Loader {
        private struct Job {
            let id: UUID
            let force: Bool
            let task: Task<Outcome, Error>
            var isRunning = true
        }

        private var latest: Job?

        func load(
            file: URL, defaults: UserDefaults, services: Services, autoUpdate: Bool, force: Bool
        ) async throws -> CFQPersistentData {
            if let latest, latest.isRunning, !force || latest.force {
                return try await result(of: latest, force: force)
            }

            latest?.task.cancel()
            let id = UUID()
            let task = Task {
                defer {
                    if self.latest?.id == id { self.latest?.isRunning = false }
                }
                return try await CFQPersistentData.load(
                    file: file, defaults: defaults, services: services, autoUpdate: autoUpdate, force: force)
            }
            let job = Job(id: id, force: force, task: task)
            latest = job
            return try await result(of: job, force: force)
        }

        private func result(of job: Job, force: Bool) async throws -> CFQPersistentData {
            var current = job
            while true {
                let result = await current.task.result
                try Task.checkCancellation()
                if case .failure(is CancellationError) = result, let latest, latest.id != current.id {
                    current = latest
                    continue
                }
                let outcome = try result.get()
                if force, let error = outcome.forceError { throw error }
                return outcome.data
            }
        }
    }

    static func loadFromCacheOrRefresh(user: CFQNUser, services: Services = .live) async throws -> CFQPersistentData {
        try await user.songCatalogLoader.load(
            file: user.cacheDirectory.appendingPathComponent(fileName),
            defaults: user.cacheDefaults, services: services, autoUpdate: user.shouldAutoUpdateSongList, force: false)
    }

    static func forceRefresh(user: CFQNUser, services: Services = .live) async throws -> CFQPersistentData {
        try await user.songCatalogLoader.load(
            file: user.cacheDirectory.appendingPathComponent(fileName),
            defaults: user.cacheDefaults, services: services, autoUpdate: user.shouldAutoUpdateSongList, force: true)
    }
}
