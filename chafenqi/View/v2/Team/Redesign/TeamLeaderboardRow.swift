//
//  TeamLeaderboardRow.swift
//  chafenqi
//
//  Row and floating "my team" bar of the team leaderboard (T14).
//

import SwiftUI

struct TeamLeaderboardRow: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let entry: TeamLeaderboardLogic.Entry
    let isMine: Bool
    let theme: SongGameTheme
    let onTap: () -> Void

    var body: some View {
        let stacked = TeamLayoutLogic.stacksRowValue(for: dynamicTypeSize)
        let innerLayout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 12))
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 12))
        return Button(action: onTap) {
            layout {
                // At accessibility sizes the rank sits above the name so "#12" is never cut off.
                innerLayout {
                    rankView
                        .frame(minWidth: 44, alignment: .leading)
                        .fixedSize(horizontal: true, vertical: false)
                    VStack(alignment: .leading, spacing: 2) {
                        let nameLayout = stacked
                            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                            : AnyLayout(HStackLayout(spacing: 6))
                        nameLayout {
                            Text(entry.team.displayName)
                                .font(.callout.weight(.semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(stacked ? 3 : 1)
                            if isMine {
                                Text("我的团队")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(theme.primaryColor(for: colorScheme))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(theme.softTintColor(for: colorScheme), in: .rect(cornerRadius: 5, style: .continuous))
                                    .fixedSize()
                            }
                        }
                        Text(entry.team.remarks)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineLimit(stacked ? 2 : 1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                if entry.participated {
                    VStack(alignment: stacked ? .leading : .trailing, spacing: 0) {
                        Text("\(entry.points)")
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .contentTransition(.numericText())
                        Text("积分").font(.caption).foregroundStyle(.secondary)
                    }
                    
                } else {
                    Text("未参加").font(.footnote).foregroundStyle(.tertiary)
                        
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, stacked ? 10 : 0)
            .frame(minHeight: 66)
            .background(isMine ? theme.primaryColor(for: colorScheme).opacity(0.07) : Color.clear)
        }
        .buttonStyle(TeamRowButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("查看团队详情")
    }

    @ViewBuilder
    private var rankView: some View {
        if let rank = entry.rank {
            LeaderboardRankBadge(rank: rank, isSelf: isMine, theme: theme)
        } else {
            Text("–").font(.subheadline.weight(.semibold)).foregroundStyle(.tertiary)
                .accessibilityLabel("未参加")
        }
    }
}

struct TeamLeaderboardDock: View {
    @Environment(\.colorScheme) private var colorScheme

    let entry: TeamLeaderboardLogic.Entry
    let standing: TeamLeaderboardLogic.Standing
    let theme: SongGameTheme

    var body: some View {
        HStack(spacing: 12) {
            Text(standing.rank.map(String.init) ?? "–")
                .font(.subheadline.weight(.bold).monospacedDigit())
                .frame(width: 34, height: 34)
                .background(Color(.tertiarySystemFill), in: .circle)
            VStack(alignment: .leading, spacing: 0) {
                Text("我的团队 · \(entry.team.displayName)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                if entry.participated {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("\(entry.points)").font(.headline.monospacedDigit())
                        Text("积分").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                    }
                } else {
                    Text("未参加").font(.headline).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let rank = standing.rank, rank > 1, let gap = standing.gapToPrevious {
                VStack(alignment: .trailing, spacing: 0) {
                    Text("距第 \(rank - 1) 名").font(.caption).foregroundStyle(.secondary)
                    Text("\(gap)").font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .teamContentColumn()
        .teamBarBackground()
        .overlay(alignment: .top) { Divider() }
        .accessibilityElement(children: .combine)
        .accessibilityShowsLargeContentViewer()
        // A floating bar must not eat the screen: cap its text at the largest standard size.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}
