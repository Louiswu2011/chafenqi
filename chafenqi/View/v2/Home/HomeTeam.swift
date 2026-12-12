//
//  HomeTeam.swift
//  chafenqi
//
//  Compact home team strip (H3) with independent TeamLanding and TeamLeaderboard actions.
//

import SwiftUI

struct HomeTeam: View {
    @Environment(\.colorScheme) private var colorScheme

    @ObservedObject var team: CFQTeam
    @ObservedObject var user: CFQNUser

    private var summary: HomeTeamSummary {
        HomeTeamSummary.resolve(team: team)
    }

    private var theme: SongGameTheme {
        SongGameTheme(currentMode: user.currentMode)
    }

    var body: some View {
        HStack(spacing: 10) {
            switch summary {
            case .loading:
                HomeTeamLoadingContent()
            case .notJoined:
                NavigationLink {
                    TeamLandingPage(team: team, user: user)
                } label: {
                    HomeTeamPrimaryLabel(
                        title: "加入或创建团队",
                        subtitle: "与同好组队挑战每周组曲",
                        badgeColor: theme.primaryColor(for: colorScheme)
                    )
                }
                .buttonStyle(.plain)

                leaderboardLink
            case .unavailable:
                NavigationLink {
                    TeamLandingPage(team: team, user: user)
                } label: {
                    HomeTeamPrimaryLabel(
                        title: "团队状态暂不可用",
                        subtitle: "点按查看并重试",
                        badgeColor: theme.primaryColor(for: colorScheme)
                    )
                }
                .buttonStyle(.plain)

                leaderboardLink
            case .joined(let name, let subtitle):
                NavigationLink {
                    TeamLandingPage(team: team, user: user)
                } label: {
                    HomeTeamPrimaryLabel(
                        title: name,
                        subtitle: subtitle,
                        badgeColor: theme.primaryColor(for: colorScheme)
                    )
                }
                .buttonStyle(.plain)

                leaderboardLink
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color(.secondarySystemGroupedBackground),
            in: .rect(cornerRadius: 16, style: .continuous)
        )
    }

    private var leaderboardLink: some View {
        NavigationLink {
            TeamLeaderboardPage(team: team, user: user)
        } label: {
            HStack(spacing: 3) {
                Text("团队榜")
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.bold))
            }
            .font(.caption.weight(.bold))
            .foregroundStyle(theme.primaryColor(for: colorScheme))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(theme.softTintColor(for: colorScheme), in: Capsule())
            .contentShape(Capsule())
            .fixedSize()
        }
        .buttonStyle(.plain)
    }
}

private struct HomeTeamPrimaryLabel: View {
    let title: String
    let subtitle: String
    let badgeColor: Color

    var body: some View {
        HStack(spacing: 12) {
            SettingsIconBadge(systemName: "person.3.fill", color: badgeColor)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text(subtitle)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(.rect)
    }
}

private struct HomeTeamLoadingContent: View {
    var body: some View {
        HStack(spacing: 12) {
            HomeShimmerBlock(width: 28, height: 28, cornerRadius: 8)

            VStack(alignment: .leading, spacing: 5) {
                HomeShimmerBlock(width: 112, height: 14, cornerRadius: 7)
                HomeShimmerBlock(width: 148, height: 11, cornerRadius: 5.5)
            }

            Spacer(minLength: 8)

            HomeShimmerBlock(width: 68, height: 26, cornerRadius: 13)
        }
    }
}

#Preview {
    NavigationStack {
        HomeTeam(team: CFQTeam(), user: CFQNUser())
            .padding()
            .background(Color(.systemGroupedBackground))
    }
}
