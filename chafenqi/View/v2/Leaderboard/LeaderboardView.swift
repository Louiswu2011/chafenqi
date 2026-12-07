//
//  LeaderboardView.swift
//  chafenqi
//
//  Created by 刘易斯 on 2024/06/29.
//

import SwiftUI

struct LeaderboardEntryData: Identifiable {
    var id = UUID()
    var index: Int
    var uid: Int
    var username: String
    var nickname: String
    var info: String
    var extraInfo: Any?
}

struct LeaderboardView: View {
    @ObservedObject var user: CFQNUser
    
    @State private var currentIndex: Int

    init(user: CFQNUser, initialTab: Int = 0) {
        self.user = user
        _currentIndex = State(initialValue: min(max(initialTab, 0), 3))
    }
    
    @State private var chuRatingLeaderboard: ChunithmRatingLeaderboard = []
    @State private var chuTotalPlayedLeaderboard: ChunithmTotalPlayedLeaderboard = []
    @State private var chuTotalScoreLeaderboard: ChunithmTotalScoreLeaderboard = []
    @State private var chuFirstLeaderboard: ChunithmFirstLeaderboard = []
    
    @State private var maiRatingLeaderboard: MaimaiRatingLeaderboard = []
    @State private var maiTotalPlayedLeaderboard: MaimaiTotalPlayedLeaderboard = []
    @State private var maiTotalScoreLeaderboard: MaimaiTotalScoreLeaderboard = []
    @State private var maiFirstLeaderboard: MaimaiFirstLeaderboard = []
    
    @State private var ratingLeaderboardData: Array<LeaderboardEntryData> = []
    @State private var totalPlayedLeaderboardData: Array<LeaderboardEntryData> = []
    @State private var totalScoreLeaderboardData: Array<LeaderboardEntryData> = []
    @State private var firstLeaderboardData: Array<LeaderboardEntryData> = []
    
    @State private var doneLoadingChunithmRatingLeaderboard = false
    @State private var doneLoadingChunithmTotalPlayedLeaderboard = false
    @State private var doneLoadingChunithmTotalScoreLeaderboard = false
    @State private var doneLoadingChunithmFirstLeaderboard = false
    
    @State private var doneLoadingMaimaiRatingLeaderboard = false
    @State private var doneLoadingMaimaiTotalPlayedLeaderboard = false
    @State private var doneLoadingMaimaiTotalScoreLeaderboard = false
    @State private var doneLoadingMaimaiFirstLeaderboard = false
    
    var body: some View {
        VStack {
            ScrollViewReader { proxy in
                LeaderboardTabView(proxy: proxy, currentIndex: $currentIndex.animation(.spring))
                    .padding(.bottom, 5)
                    .onChange(of: currentIndex) { value in
                        withAnimation {
                            proxy.scrollTo(currentIndex)
                        }
                    }
            }
            TabView(selection: $currentIndex) {
                if user.currentMode == 0 {
                    LeaderboardScrollView(doneLoading: $doneLoadingChunithmRatingLeaderboard, data: $ratingLeaderboardData)
                        .tag(0)
                        .onChange(of: doneLoadingChunithmRatingLeaderboard) { value in
                            if value && !chuRatingLeaderboard.isEmpty {
                                ratingLeaderboardData = chuRatingLeaderboard.enumerated().map { (index, entry) in
                                    LeaderboardEntryData(index: index, uid: entry.uid, username: entry.username, nickname: entry.nickname, info: String(format: "%.2f", entry.rating))
                                }
                            }
                        }
                    LeaderboardScrollView(doneLoading: $doneLoadingChunithmTotalScoreLeaderboard, data: $totalScoreLeaderboardData)
                        .tag(1)
                        .onChange(of: doneLoadingChunithmTotalScoreLeaderboard) { value in
                            if value && !chuTotalScoreLeaderboard.isEmpty {
                                totalScoreLeaderboardData = chuTotalScoreLeaderboard.enumerated().map { (index, entry) in
                                    LeaderboardEntryData(index: index, uid: entry.uid, username: entry.username, nickname: entry.nickname, info: String(entry.totalScore))
                                }
                            }
                        }
                    LeaderboardScrollView(doneLoading: $doneLoadingChunithmTotalPlayedLeaderboard, data: $totalPlayedLeaderboardData)
                        .tag(2)
                        .onChange(of: doneLoadingChunithmTotalPlayedLeaderboard) { value in
                            if value && !chuTotalPlayedLeaderboard.isEmpty {
                                totalPlayedLeaderboardData = chuTotalPlayedLeaderboard.enumerated().map { (index, entry) in
                                    LeaderboardEntryData(index: index, uid: entry.uid, username: entry.username, nickname: entry.nickname, info: String(entry.totalPlayed))
                                }
                            }
                        }
                    LeaderboardScrollView(doneLoading: $doneLoadingChunithmFirstLeaderboard, data: $firstLeaderboardData)
                        .tag(3)
                        .onChange(of: doneLoadingChunithmFirstLeaderboard) { value in
                            if value && !chuFirstLeaderboard.isEmpty {
                                firstLeaderboardData = chuFirstLeaderboard.enumerated().map { (index, entry) in
                                    LeaderboardEntryData(index: index, uid: entry.uid, username: entry.username, nickname: entry.nickname, info: String(entry.firstCount))
                                }
                            }
                        }
                } else if user.currentMode == 1 {
                    LeaderboardScrollView(doneLoading: $doneLoadingMaimaiRatingLeaderboard, data: $ratingLeaderboardData)
                        .tag(0)
                        .onChange(of: doneLoadingMaimaiRatingLeaderboard) { value in
                            if value && !maiRatingLeaderboard.isEmpty {
                                ratingLeaderboardData = maiRatingLeaderboard.enumerated().map { (index, entry) in
                                    LeaderboardEntryData(index: index, uid: entry.uid, username: entry.username, nickname: entry.nickname, info: String(entry.rating))
                                }
                            }
                        }
                    LeaderboardScrollView(doneLoading: $doneLoadingMaimaiTotalScoreLeaderboard, data: $totalScoreLeaderboardData)
                        .tag(1)
                        .onChange(of: doneLoadingMaimaiTotalScoreLeaderboard) { value in
                            if value && !maiTotalScoreLeaderboard.isEmpty {
                                totalScoreLeaderboardData = maiTotalScoreLeaderboard.enumerated().map { (index, entry) in
                                    LeaderboardEntryData(index: index, uid: entry.uid, username: entry.username, nickname: entry.nickname, info: String(format: "%.4f", entry.totalAchievements) + "%")
                                }
                            }
                        }
                    LeaderboardScrollView(doneLoading: $doneLoadingMaimaiTotalPlayedLeaderboard, data: $totalPlayedLeaderboardData)
                        .tag(2)
                        .onChange(of: doneLoadingMaimaiTotalPlayedLeaderboard) { value in
                            if !maiTotalPlayedLeaderboard.isEmpty {
                                totalPlayedLeaderboardData = maiTotalPlayedLeaderboard.enumerated().map { (index, entry) in
                                    LeaderboardEntryData(index: index, uid: entry.uid, username: entry.username, nickname: entry.nickname, info: String(entry.totalPlayed))
                                }
                            }
                        }
                    LeaderboardScrollView(doneLoading: $doneLoadingMaimaiFirstLeaderboard, data: $firstLeaderboardData)
                        .tag(3)
                        .onChange(of: doneLoadingMaimaiFirstLeaderboard) { value in
                            if value && !maiFirstLeaderboard.isEmpty {
                                firstLeaderboardData = maiFirstLeaderboard.enumerated().map { (index, entry) in
                                    LeaderboardEntryData(index: index, uid: entry.uid, username: entry.username, nickname: entry.nickname, info: String(entry.firstCount))
                                }
                            }
                        }
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
        .navigationTitle("排行榜")
        .navigationBarTitleDisplayMode(.inline)
        .id(user.currentMode)
        .task(id: user.currentMode) {
            await loadVar()
        }
    }
    
    func loadVar() async {
        if user.currentMode == 0 {
            // Chunithm
            async let rating: Void = loadChunithmRating()
            async let totalScore: Void = loadChunithmTotalScore()
            async let totalPlayed: Void = loadChunithmTotalPlayed()
            async let first: Void = loadChunithmFirst()
            _ = await (rating, totalScore, totalPlayed, first)
        } else if user.currentMode == 1 {
            // Maimai
            async let rating: Void = loadMaimaiRating()
            async let totalScore: Void = loadMaimaiTotalScore()
            async let totalPlayed: Void = loadMaimaiTotalPlayed()
            async let first: Void = loadMaimaiFirst()
            _ = await (rating, totalScore, totalPlayed, first)
        }
    }
    
    // A cancelled fetch must neither store its (empty) result nor mark the list as loaded.
    private func loadChunithmRating() async {
        guard !doneLoadingChunithmRatingLeaderboard else { return }
        let result = await CFQStatsServer.fetchTotalLeaderboard(authToken: user.jwtToken, game: .Chunithm, type: ChunithmRatingLeaderboard.self) ?? []
        guard !Task.isCancelled else { return }
        chuRatingLeaderboard = result
        doneLoadingChunithmRatingLeaderboard = true
    }
    
    private func loadChunithmTotalScore() async {
        guard !doneLoadingChunithmTotalScoreLeaderboard else { return }
        let result = await CFQStatsServer.fetchTotalLeaderboard(authToken: user.jwtToken, game: .Chunithm, type: ChunithmTotalScoreLeaderboard.self) ?? []
        guard !Task.isCancelled else { return }
        chuTotalScoreLeaderboard = result
        doneLoadingChunithmTotalScoreLeaderboard = true
    }
    
    private func loadChunithmTotalPlayed() async {
        guard !doneLoadingChunithmTotalPlayedLeaderboard else { return }
        let result = await CFQStatsServer.fetchTotalLeaderboard(authToken: user.jwtToken, game: .Chunithm, type: ChunithmTotalPlayedLeaderboard.self) ?? []
        guard !Task.isCancelled else { return }
        chuTotalPlayedLeaderboard = result
        doneLoadingChunithmTotalPlayedLeaderboard = true
    }
    
    private func loadChunithmFirst() async {
        guard !doneLoadingChunithmFirstLeaderboard else { return }
        let result = await CFQStatsServer.fetchTotalLeaderboard(authToken: user.jwtToken, game: .Chunithm, type: ChunithmFirstLeaderboard.self) ?? []
        guard !Task.isCancelled else { return }
        chuFirstLeaderboard = result
        doneLoadingChunithmFirstLeaderboard = true
    }
    
    private func loadMaimaiRating() async {
        guard !doneLoadingMaimaiRatingLeaderboard else { return }
        let result = await CFQStatsServer.fetchTotalLeaderboard(authToken: user.jwtToken, game: .Maimai, type: MaimaiRatingLeaderboard.self) ?? []
        guard !Task.isCancelled else { return }
        maiRatingLeaderboard = result
        doneLoadingMaimaiRatingLeaderboard = true
    }
    
    private func loadMaimaiTotalScore() async {
        guard !doneLoadingMaimaiTotalScoreLeaderboard else { return }
        let result = await CFQStatsServer.fetchTotalLeaderboard(authToken: user.jwtToken, game: .Maimai, type: MaimaiTotalScoreLeaderboard.self) ?? []
        guard !Task.isCancelled else { return }
        maiTotalScoreLeaderboard = result
        doneLoadingMaimaiTotalScoreLeaderboard = true
    }
    
    private func loadMaimaiTotalPlayed() async {
        guard !doneLoadingMaimaiTotalPlayedLeaderboard else { return }
        let result = await CFQStatsServer.fetchTotalLeaderboard(authToken: user.jwtToken, game: .Maimai, type: MaimaiTotalPlayedLeaderboard.self) ?? []
        guard !Task.isCancelled else { return }
        maiTotalPlayedLeaderboard = result
        doneLoadingMaimaiTotalPlayedLeaderboard = true
    }
    
    private func loadMaimaiFirst() async {
        guard !doneLoadingMaimaiFirstLeaderboard else { return }
        let result = await CFQStatsServer.fetchTotalLeaderboard(authToken: user.jwtToken, game: .Maimai, type: MaimaiFirstLeaderboard.self) ?? []
        guard !Task.isCancelled else { return }
        maiFirstLeaderboard = result
        doneLoadingMaimaiFirstLeaderboard = true
    }
}

struct LeaderboardScrollView: View {
    @Binding var doneLoading: Bool
    @Binding var data: Array<LeaderboardEntryData>
    
    var body: some View {
        ZStack {
            if !doneLoading {
                VStack {
                    ProgressView()
                        .padding(.bottom)
                    Text("加载数据中...")
                }
            } else {
                ScrollView(.vertical) {
                    LazyVStack(alignment: .center ,spacing: 20) {
                        ForEach(data) { item in
                            LeaderboardEntryColumn(item: item)
                                .padding(.horizontal)
                        }
                    }
                }
            }
        }
    }
}

struct LeaderboardEntryColumn: View {
    var item: LeaderboardEntryData
    
    var body: some View {
        let displayName = item.nickname.isEmpty ? item.username : item.nickname
        
        HStack {
            Text(verbatim: "#\(item.index + 1)")
                .frame(width: 55)
            Text(displayName.transformingHalfwidthFullwidth())
            Spacer()
            
            HStack {
                Text(item.info)
            }
        }
    }
}

let maiShortenDiffs = ["B", "A", "E", "M", "R"]
let chuShortenDiffs = ["B", "A", "E", "M", "U"]
struct LeaderboardFirstEntryColumn: View {
    @State private var detailed = false
    var item: LeaderboardEntryData
    
    var body: some View {
        HStack {
            Text(verbatim: "#\(item.index + 1)")
                .frame(width: 55)
            Text(item.nickname.transformingHalfwidthFullwidth())
            Spacer()
            if let extraInfo = item.extraInfo {
                if let info = extraInfo as? Array<ChunithmFirstLeaderboardMusicEntry> {
                    if detailed {
                        HStack(alignment: .center) {
                            ForEach(Array(info.getFirstPerDifficulty().enumerated()), id: \.0) { (index, item) in
                                HStack(alignment: .center, spacing: 5) {
                                    Text(chuShortenDiffs[index])
                                        .bold()
                                        .foregroundColor(chunithmLevelColor[index] ?? .black)
                                    Text(verbatim: "\(item)")
                                }
                            }
                        }
                    } else {
                        Text(verbatim: "\(item.info)")
                    }
                } else if let info = extraInfo as? Array<MaimaiFirstLeaderboardMusicEntry> {
                    if detailed {
                        HStack(alignment: .center) {
                            ForEach(Array(info.getFirstPerDifficulty().enumerated()), id: \.0) { (index, item) in
                                HStack(alignment: .center, spacing: 5) {
                                    Text(maiShortenDiffs[index])
                                        .bold()
                                        .foregroundColor(maimaiLevelColor[index] ?? .black)
                                    Text(verbatim: "\(item)")
                                }
                            }
                        }
                    } else {
                        Text(verbatim: "\(item.info)")
                    }
                }
            }
        }
        .onTapGesture {
            withAnimation {
                detailed = !detailed
            }
        }
    }
}


