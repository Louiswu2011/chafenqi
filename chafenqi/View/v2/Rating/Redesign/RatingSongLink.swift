//
//  RatingSongLink.swift
//  chafenqi
//
//  Pushes to the song detail page when the song exists in the library; otherwise renders plain content.
//

import SwiftUI

struct RatingSongLink<Content: View>: View {
    let user: CFQNUser
    let row: RatingRowModel
    @ViewBuilder var content: Content

    var body: some View {
        if let song = row.maiSong {
            NavigationLink {
                SongDetailView(user: user, maiSong: song, initialLevelIndex: row.levelIndex)
            } label: {
                content
            }
            .buttonStyle(.plain)
        } else if let song = row.chuSong {
            NavigationLink {
                SongDetailView(user: user, chuSong: song, initialLevelIndex: row.levelIndex)
            } label: {
                content
            }
            .buttonStyle(.plain)
        } else {
            content
        }
    }
}
