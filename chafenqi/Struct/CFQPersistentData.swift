//
//  CFQSonglist.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/3/18.
//

import Foundation
import SwiftUI
import FirebasePerformance

@MainActor
class CFQPersistentData: ObservableObject {
    @Published var chunithm: Chunithm = Chunithm()
    @Published var maimai: Maimai = Maimai()
    
    var shouldReload = true
    
    struct Chunithm {
        @AppStorage("loadedChunithmMusics") var loadedMusics: Data = Data()
        @AppStorage("chartIDMap") var mapData = Data()
        var musics: Array<ChunithmMusicData> = []
        
        static func hasCache() -> Bool {
            @AppStorage("loadedChunithmMusics") var loadedMusics: Data = Data()
            return !loadedMusics.isEmpty
        }
    }
    
    struct Maimai {
        @AppStorage("loadedMaimaiSongs") var loadedSongs: Data = Data()
        @AppStorage("loadedMaimaiVersions") var loadedVersions: Data = Data()
        @AppStorage("loadedMaimaiGenres") var loadedGenres: Data = Data()
        
        var songlist: Array<MaimaiSongData> = []
        var versionList: Array<MaimaiVersionData> = []
        var genreList: Array<MaimaiGenreData> = []
        var levelList: Array<String> = []
        
        static func hasCache() -> Bool {
            @AppStorage("loadedMaimaiSongs") var loadedSongs: Data = Data()
            @AppStorage("loadedMaimaiVersions") var loadedVersions: Data = Data()
            @AppStorage("loadedMaimaiGenres") var loadedGenres: Data = Data()
            
            return !loadedSongs.isEmpty && !loadedVersions.isEmpty && !loadedGenres.isEmpty
        }
    }
    
    // MARK: Decoding (off the main actor)

    nonisolated static func decodeChunithm(_ data: Data) async throws -> [ChunithmMusicData] {
        try JSONDecoder().decode(Array<ChunithmMusicData>.self, from: data)
    }

    nonisolated static func decodeMaimai(songs: Data, versions: Data, genres: Data) async throws
        -> (songs: [MaimaiSongData], versions: [MaimaiVersionData], genres: [MaimaiGenreData], levels: [String])
    {
        let decoder = JSONDecoder()
        let songlist = try decoder.decode(Array<MaimaiSongData>.self, from: songs)
        let versionList = try decoder.decode(Array<MaimaiVersionData>.self, from: versions)
        let genreList = try decoder.decode(Array<MaimaiGenreData>.self, from: genres)
        return (songlist, versionList, genreList, levelList(of: songlist))
    }

    nonisolated static func levelList(of songlist: [MaimaiSongData]) -> [String] {
        songlist.filter { song in song.basicInfo.genre != "宴会場" }.flatMap { song in song.level }.unique.sorted { a, b in
            Double(a.replacingOccurrences(of: "+", with: ".5")) ?? 0.0 < Double(b.replacingOccurrences(of: "+", with: ".5")) ?? 0.0
        }
    }

    private func applyChunithm(musics: [ChunithmMusicData]) throws {
        var value = self.chunithm
        value.musics = musics
        let path = Bundle.main.url(forResource: "IdMap", withExtension: "json")
        value.mapData = try Data(contentsOf: path!)
        self.chunithm = value
    }

    private func applyMaimai(decoded: (songs: [MaimaiSongData], versions: [MaimaiVersionData], genres: [MaimaiGenreData], levels: [String])) {
        var value = self.maimai
        value.songlist = decoded.songs
        value.versionList = decoded.versions
        value.genreList = decoded.genres
        value.levelList = decoded.levels
        self.maimai = value
    }

    private func loadChunithm() async throws {
        let musics = try await Self.decodeChunithm(self.chunithm.loadedMusics)
        try applyChunithm(musics: musics)
    }

    private func reloadChunithm() async throws {
        try await self.chunithm.loadedMusics = CFQChunithmServer.fetchMusicData()

        let musics = try await Self.decodeChunithm(self.chunithm.loadedMusics)
        try applyChunithm(musics: musics)
    }

    private func loadMaimai() async throws {
        let decoded = try await Self.decodeMaimai(
            songs: maimai.loadedSongs, versions: maimai.loadedVersions, genres: maimai.loadedGenres)
        applyMaimai(decoded: decoded)
    }

    private func reloadMaimai() async throws {
        async let songsData = CFQMaimaiServer.fetchMusicData()
        async let versionsData = CFQMaimaiServer.fetchVersionData()
        async let genresData = CFQMaimaiServer.fetchGenreData()

        let (songs, versions, genres) = try await (songsData, versionsData, genresData)
        let decoded = try await Self.decodeMaimai(
            songs: songs, versions: versions, genres: genres)

        self.maimai.loadedSongs = songs
        self.maimai.loadedVersions = versions
        self.maimai.loadedGenres = genres
        applyMaimai(decoded: decoded)
    }
    
    func update() async throws {
        let updateTrace = Performance.startTrace(name: "update_persistent_data")
        try await reloadMaimai()
        try await reloadChunithm()
        
        shouldReload = false
        updateTrace?.stop()
    }
    
    func loadFromCache() async throws {
        let songs = maimai.loadedSongs
        let versions = maimai.loadedVersions
        let genres = maimai.loadedGenres
        let musics = chunithm.loadedMusics

        async let decodedMai = Self.decodeMaimai(songs: songs, versions: versions, genres: genres)
        async let decodedChu = Self.decodeChunithm(musics)

        let (mai, chu) = try await (decodedMai, decodedChu)
        applyMaimai(decoded: mai)
        try applyChunithm(musics: chu)

        shouldReload = false
    }
    
    func refresh() async throws {
        shouldReload = true
        try await update()
    }
    
    /// A `nil` remote version means the check failed: keep using the cache.
    nonisolated static func shouldRefresh(localVersion: String, remoteVersion: String?) -> Bool {
        guard let remoteVersion else { return false }
        return localVersion != remoteVersion
    }
    
    /// The closures default to the live server and `AppStorage` caches; tests inject their own.
    static func loadFromCacheOrRefresh(
        user: CFQNUser,
        checkVersion: @escaping @Sendable (String) async -> String? = { await CFQStatsServer.checkSongListVersion(tag: $0) },
        hasCache: () -> Bool = { Maimai.hasCache() && Chunithm.hasCache() },
        download: (CFQPersistentData) async throws -> Void = { try await $0.update() },
        loadCache: (CFQPersistentData) async throws -> Void = { try await $0.loadFromCache() }
    ) async throws -> CFQPersistentData {
        let data = CFQPersistentData()
        
        if user.shouldAutoUpdateSongList {
            // Check for new updates concurrently
            async let latestMaiTask = checkVersion("maimai_song_list")
            async let latestChuTask = checkVersion("chunithm_song_list")
            let (latestMai, latestChu) = await (latestMaiTask, latestChuTask)
            
            let maiChanged = shouldRefresh(localVersion: user.maimaiSongListVersion, remoteVersion: latestMai)
            let chuChanged = shouldRefresh(localVersion: user.chunithmSongListVersion, remoteVersion: latestChu)
            if maiChanged || chuChanged {
                print("[CFQPersistentData] New data found, downloading...")
                do {
                    try await download(data)
                    if let latestMai { user.maimaiSongListVersion = latestMai }
                    if let latestChu { user.chunithmSongListVersion = latestChu }
                    return data
                } catch {
                    // Keep the old versions so the next launch tries again.
                    guard hasCache() else { throw error }
                    print("[CFQPersistentData] Update failed (\(error)), falling back to cache.")
                }
            } else {
                print("[CFQPersistentData] Music data is up to date.")
            }
        } else {
            print("[CFQPersistentData] Auto update skipped by user.")
        }
        
        if hasCache() {
            try await loadCache(data)
            data.shouldReload = false
            print("[CFQPersistentData] Persistent data cache loaded.")
            return data
        } else {
            try await download(data)
            print("[CFQPersistentData] Persistent data downloaded.")
            return data
        }
    }
    
    static func forceRefresh() async throws -> CFQPersistentData {
        let data = CFQPersistentData()
        try await data.update()
        print("[CFQPersistentData] Persistent data downloaded.")
        return data
    }
}
