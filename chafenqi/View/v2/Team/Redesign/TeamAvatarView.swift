//
//  TeamAvatarView.swift
//  chafenqi
//
//  Member avatar: the player's character image, or a tinted circle with the first letter of the
//  nickname while it is empty, loading or failed. Reused by the team home, sheets and admin pages.
//

import SwiftUI

struct TeamAvatarView: View {
    let urlString: String
    let nickname: String
    let userId: Int
    var size: CGFloat = 44
    /// Placeholder for a member who left the team: gray silhouette instead of a letter.
    var departed = false

    private static let palette: [Color] = [
        Color(red: 0.36, green: 0.55, blue: 0.95), Color(red: 0.30, green: 0.72, blue: 0.55),
        Color(red: 0.93, green: 0.58, blue: 0.25), Color(red: 0.80, green: 0.42, blue: 0.75),
        Color(red: 0.90, green: 0.40, blue: 0.45), Color(red: 0.45, green: 0.50, blue: 0.85),
        Color(red: 0.25, green: 0.70, blue: 0.78), Color(red: 0.65, green: 0.60, blue: 0.30),
    ]

    init(member: TeamMember, size: CGFloat = 44) {
        self.init(urlString: member.avatar, nickname: member.nickname, userId: member.userId, size: size)
    }

    init(urlString: String, nickname: String, userId: Int, size: CGFloat = 44, departed: Bool = false) {
        self.urlString = urlString
        self.nickname = nickname
        self.userId = userId
        self.size = size
        self.departed = departed
    }

    private var url: URL? {
        urlString.isEmpty || departed ? nil : URL(string: urlString)
    }

    var body: some View {
        ZStack {
            fallback
            if let url {
                TeamAvatarImage(url: url)
            }
        }
        .frame(width: size, height: size)
        .clipShape(.circle)
        .accessibilityHidden(true)
    }

    private var fallback: some View {
        Circle()
            .fill(departed ? Color(.systemGray3) : Self.palette[TeamAvatarLogic.paletteIndex(userId: userId, count: Self.palette.count)])
            .overlay {
                if departed {
                    Image(systemName: "person.fill")
                        .font(.system(size: size * 0.45))
                        .foregroundStyle(.white)
                } else {
                    Text(TeamAvatarLogic.initial(of: nickname))
                        .font(.system(size: size * 0.4, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                }
            }
    }
}

/// Loads through the shared `ImageLoader`; draws nothing until the image is there, so the fallback stays visible on failure.
private struct TeamAvatarImage: View {
    @StateObject private var loader: ImageLoader

    init(url: URL) {
        _loader = StateObject(wrappedValue: ImageLoader(url: url, maxPixelSize: 160))
    }

    var body: some View {
        Group {
            if let image = loader.image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Color.clear
            }
        }
        .onAppear(perform: loader.load)
    }
}

#Preview {
    HStack {
        TeamAvatarView(urlString: "", nickname: "小王", userId: 1)
        TeamAvatarView(urlString: "", nickname: "abc", userId: 2, size: 36)
        TeamAvatarView(urlString: "", nickname: "", userId: 3, departed: true)
    }
}
