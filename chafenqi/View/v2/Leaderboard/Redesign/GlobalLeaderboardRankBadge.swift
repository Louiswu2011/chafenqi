//
//  GlobalLeaderboardRankBadge.swift
//  chafenqi
//
//  Rank label: gold/silver/bronze capsule for the podium, plain secondary text otherwise.
//

import SwiftUI

struct GlobalLeaderboardRankBadge: View {
    @Environment(\.colorScheme) private var colorScheme

    let rank: Int
    var isSelf: Bool = false
    var theme: SongGameTheme = .maimai
    var minWidth: CGFloat = 44

    var body: some View {
        if let medal = SongRankMedalStyle.style(for: rank) {
            Text(verbatim: "#\(rank)")
                .font(.caption.weight(.bold).monospacedDigit())
                .foregroundStyle(medal.foreground.swiftUIColor)
                .lineLimit(1)
                .padding(.horizontal, 8)
                .frame(minWidth: 36, minHeight: 24)
                .background(Capsule().fill(medal.background.swiftUIColor))
                .frame(minWidth: minWidth, alignment: .leading)
        } else {
            Text(verbatim: "#\(HomeRedesignFormatting.groupedInteger(rank))")
                .font(.subheadline.weight(isSelf ? .bold : .semibold).monospacedDigit())
                .foregroundStyle(isSelf ? theme.primaryColor(for: colorScheme) : .secondary)
                .lineLimit(1)
                .padding(.leading, 4)
                .frame(minWidth: minWidth, alignment: .leading)
        }
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 12) {
        GlobalLeaderboardRankBadge(rank: 1)
        GlobalLeaderboardRankBadge(rank: 3)
        GlobalLeaderboardRankBadge(rank: 128)
        GlobalLeaderboardRankBadge(rank: 1042, isSelf: true)
    }
    .padding()
}
