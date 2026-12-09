//
//  HomeLeaderboard.swift
//  chafenqi
//
//  2x2 national leaderboard overview section (H7) with parallel fetching.
//

import SwiftUI

struct HomeLeaderboard: View {
    @ObservedObject var user: CFQNUser
    var onSwitchTab: ((RootTab) -> Void)? = nil

    @State private var isLoading = false

    private var goToUpdater: (() -> Void)? {
        onSwitchTab.map { callback in { callback(.updater) } }
    }

    private var isMaimai: Bool {
        user.currentMode == 1
    }

    private var items: [HomeLeaderboardItem] {
        if isMaimai {
            return HomeLeaderboardCardLogic.maimaiItems(
                ratingRank: user.maimai.custom.ratingRank,
                totalScoreRank: user.maimai.custom.totalScoreRank,
                totalPlayedRank: user.maimai.custom.totalPlayedRank,
                firstRank: user.maimai.custom.firstRank
            )
        } else {
            return HomeLeaderboardCardLogic.chunithmItems(
                ratingRank: user.chunithm.custom.ratingRank,
                totalScoreRank: user.chunithm.custom.totalScoreRank,
                totalPlayedRank: user.chunithm.custom.totalPlayedRank,
                firstRank: user.chunithm.custom.firstRank
            )
        }
    }

    private var taskKey: String {
        "\(user.sessionID.uuidString)-\(user.currentMode)-\(user.isPremium)"
    }

    var body: some View {
        let currentItems = items

        VStack(alignment: .leading, spacing: 0) {
            if !user.isPremium {
                HomeSectionHeader(
                    title: "排行榜",
                    isMaimai: isMaimai
                )
                HomeProLockCard(
                    title: "国服排名速览",
                    subtitle: "会员可查看国服实时排名",
                    isMaimai: isMaimai
                ) {
                    NotPremiumView(user: user)
                }
            } else {
                HomeSectionHeader(title: "排行榜", isMaimai: isMaimai) {
                    LeaderboardView(user: user, onGoToUpdater: goToUpdater)
                }

                if isLoading && currentItems.allSatisfy({ !$0.hasEntry }) {
                    HomeLeaderboardSkeletonCard()
                } else {
                    HomeLeaderboardGridCard(user: user, items: currentItems, onGoToUpdater: goToUpdater)
                }
            }
        }
        #if DEBUG
        .accessibilityIdentifier("home.leaderboard")
        #endif
        .task(id: taskKey) {
            await loadRanksIfNeeded()
        }
    }

    private func loadRanksIfNeeded() async {
        guard user.didLogin, user.isPremium, !user.jwtToken.isEmpty else {
            isLoading = false
            return
        }

        let mode = user.currentMode
        let session = user.sessionID
        isLoading = true

        defer {
            if !Task.isCancelled, user.sessionID == session, user.currentMode == mode {
                isLoading = false
            }
        }

        await GlobalLeaderboardRankRefresher.refresh(user: user)
    }
}

private struct HomeLeaderboardGridCard: View {
    @ObservedObject var user: CFQNUser
    let items: [HomeLeaderboardItem]
    var onGoToUpdater: (() -> Void)? = nil

    var body: some View {
        if items.count >= 4 {
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    HomeLeaderboardQuadrant(user: user, onGoToUpdater: onGoToUpdater, item: items[0])
                    Color(.separator)
                        .frame(width: 0.5)
                    HomeLeaderboardQuadrant(user: user, onGoToUpdater: onGoToUpdater, item: items[1])
                }
                .fixedSize(horizontal: false, vertical: true)

                Color(.separator)
                    .frame(height: 0.5)

                HStack(spacing: 0) {
                    HomeLeaderboardQuadrant(user: user, onGoToUpdater: onGoToUpdater, item: items[2])
                    Color(.separator)
                        .frame(width: 0.5)
                    HomeLeaderboardQuadrant(user: user, onGoToUpdater: onGoToUpdater, item: items[3])
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .background(
                Color(.secondarySystemGroupedBackground),
                in: .rect(cornerRadius: 20, style: .continuous)
            )
        }
    }
}

private struct HomeLeaderboardQuadrant: View {
    @ObservedObject var user: CFQNUser
    var onGoToUpdater: (() -> Void)? = nil
    let item: HomeLeaderboardItem

    var body: some View {
        NavigationLink {
            LeaderboardView(user: user, initialTab: item.initialTab, onGoToUpdater: onGoToUpdater)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 4) {
                    Text(item.title)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }

                Text(item.rankText)
                    .font(.system(size: 24, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.primary)
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Text(item.valueText)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

private struct HomeLeaderboardSkeletonCard: View {
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                skeletonCell
                Color(.separator).frame(width: 0.5)
                skeletonCell
            }
            .fixedSize(horizontal: false, vertical: true)

            Color(.separator).frame(height: 0.5)

            HStack(spacing: 0) {
                skeletonCell
                Color(.separator).frame(width: 0.5)
                skeletonCell
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .background(
            Color(.secondarySystemGroupedBackground),
            in: .rect(cornerRadius: 20, style: .continuous)
        )
    }

    private var skeletonCell: some View {
        VStack(alignment: .leading, spacing: 8) {
            HomeShimmerBlock(width: 72, height: 12, cornerRadius: 6)
            HomeShimmerBlock(width: 64, height: 24, cornerRadius: 8)
            HomeShimmerBlock(width: 84, height: 12, cornerRadius: 6)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview {
    NavigationStack {
        HomeLeaderboard(user: CFQNUser())
            .padding()
            .background(Color(.systemGroupedBackground))
    }
}
