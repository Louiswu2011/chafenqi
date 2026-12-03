//
//  SongListView.swift
//  chafenqi
//
//  Created by 刘易斯 on 2024/08/27.
//

import Foundation
import SwiftUI

struct SongListView: View {
    @ObservedObject var user: CFQNUser
    
    @State private var showFilterView: Bool = false
    @State private var searchText: String = ""
    
    @State private var chuSongList: [ChunithmMusicData] = []
    @State private var maiSongList: [MaimaiSongData] = []
    
    @State private var chuPlayedId: [Int] = []
    @State private var maiPlayedId: [Int] = []
    @State private var chuContext = SongListFilter.ChunithmContext(favList: "", playedIds: [])
    @State private var maiDuplicateTitles: Set<String> = []
    
    @State private var chuOption: SongListFilterOptions = SongListFilterOptions()
    @State private var maiOption: SongListFilterOptions = SongListFilterOptions()
    
    var body: some View {
        VStack {
            List {
                if user.currentMode == 0 && !chuSongList.isEmpty {
                    ForEach(chuSongList, id: \.musicID) { entry in
                        SongItemView(user: user, chuSong: entry)
                    }
                } else if user.currentMode == 1 && !maiSongList.isEmpty {
                    ForEach(maiSongList, id: \.musicId) { entry in
                        SongItemView(user: user, maiSong: entry, duplicateTitles: maiDuplicateTitles)
                    }
                }
            }
        }
        .onAppear {
            loadVar()
        }
        .searchable(text: $searchText, prompt: Text("搜索标题或曲师"))
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled(true)
        .navigationTitle("歌曲列表")
        .analyticsScreen(name: "songlist_screen")
        .toolbar {
            NavigationLink(isActive: $showFilterView) {
                SongListFilterView(
                    user: user,
                    selection: user.currentMode == 0 ? $chuOption : $maiOption,
                    showFilterView: $showFilterView
                )
            } label: {
                Image(systemName: "line.3.horizontal.decrease.circle")
            }
        }
        .onChange(of: searchText) { _ in
            refresh()
        }
        .onSubmit(of: .search) {
            refresh()
        }
    }
    
    func loadVar() {
        chuPlayedId = user.chunithm.best.map { entry in entry.associatedSong?.musicID ?? 0 }
        maiPlayedId = user.maimai.best.map { entry in entry.associatedSong?.musicId ?? 0 }
        chuContext = SongListFilter.ChunithmContext(favList: user.remoteOptions.chunithmFavList, playedIds: chuPlayedId)
        maiDuplicateTitles = SongListFilter.duplicateTitles(in: user.data.maimai.songlist)
        refresh()
    }
    
    func refresh() {
        if user.currentMode == 0 {
            chuSongList = SongListFilter.chunithm(songs: user.data.chunithm.musics, option: chuOption,
                                                  searchText: searchText, context: chuContext)
        } else if user.currentMode == 1 {
            let context = SongListFilter.MaimaiContext(
                option: maiOption, favList: user.remoteOptions.maimaiFavList, playedIds: maiPlayedId,
                versionList: user.data.maimai.versionList, genreList: user.data.maimai.genreList)
            maiSongList = SongListFilter.maimai(songs: user.data.maimai.songlist, option: maiOption,
                                                searchText: searchText, context: context)
        }
    }
    
    func searchChunithm(prompt: String) -> [ChunithmMusicData] {
        if prompt.isEmpty {
            return chuSongList
        } else {
            return chuSongList.filterTitleAndArtist(keyword: prompt)
        }
    }
    
    func searchMaimai(prompt: String) -> [MaimaiSongData] {
        if prompt.isEmpty {
            return maiSongList
        } else {
            return maiSongList.filterTitleAndArtist(keyword: prompt)
        }
    }
}
