//
//  TeamHomeHeader.swift
//  chafenqi
//
//  T4 name card: team name, style and leader chips, member avatar stack, description, KPI card
//  with team code, and the leader-only pending-requests row.
//

import SwiftUI

struct TeamHomeHeader: View {
    @Environment(\.colorScheme) private var colorScheme

    let team: TeamInfo
    let rank: TeamCardLogic.RankDisplay
    let theme: SongGameTheme
    let isLeader: Bool
    let onShowMembers: () -> Void
    let onShowRanking: () -> Void
    let onShowPending: () -> Void
    let onCopyCode: () -> Void
    /// Coordinate space of the scroll container and the bottom edge of the navigation bar in it;
    /// the inline nav title fades in as the card title scrolls under the bar.
    let scrollSpace: String
    let barBottom: CGFloat
    @Binding var navTitleOpacity: Double

    private var info: TeamBasicInfo { team.info }
    private var leader: TeamMember? { team.members.first { $0.userId == info.leaderUserId } }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(info.displayName)
                .font(.system(size: 26, weight: .bold))
                .lineLimit(2)
                .accessibilityAddTraits(.isHeader)
                .onGeometryChange(for: Double.self) { proxy in
                    TeamHomeLogic.quantizedNavTitleOpacity(
                        titleMaxY: proxy.frame(in: .named(scrollSpace)).maxY, barBottom: barBottom)
                } action: { navTitleOpacity = $0 }
            chips.padding(.top, 7)
            memberStack.padding(.top, 8)
            if !info.remarks.isEmpty {
                TeamExpandableText(text: info.remarks, lineLimit: 2, font: .callout)
                    .padding(.top, 6)
            }
            kpiCard.padding(.top, 14)
            if isLeader && !team.pendingMembers.isEmpty {
                pendingNotice.padding(.top, 14)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Chips

    private var chips: some View {
        HStack(spacing: 6) {
            if !info.style.isEmpty {
                TeamChip(text: info.style, tone: .tint(theme))
            }
            TeamChip(
                text: leader?.nickname.transformingHalfwidthFullwidth() ?? "未知",
                systemImage: "crown.fill")
        }
    }

    // MARK: Member stack

    private var memberStack: some View {
        let row = TeamCardLogic.avatarRow(members: team.members, leaderUserId: info.leaderUserId)
        return Button(action: onShowMembers) {
            HStack(spacing: 10) {
                HStack(spacing: -9) {
                    ForEach(row.shown) { member in
                        TeamAvatarView(member: member, size: 34)
                            .overlay { Circle().strokeBorder(Color(.systemGroupedBackground), lineWidth: 2.5) }
                    }
                    if row.overflow > 0 {
                        Text("+\(row.overflow)")
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 34, height: 34)
                            .background(Color(.tertiarySystemFill), in: .circle)
                            .overlay { Circle().strokeBorder(Color(.systemGroupedBackground), lineWidth: 2.5) }
                    }
                }
                Text("\(team.members.count) 名成员")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
                Spacer(minLength: 0)
            }
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("查看全部 \(team.members.count) 名成员")
    }

    // MARK: KPI

    private var kpiCard: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                kpi(label: "本月积分") {
                    Text("\(info.currentActivityPoints)")
                        .contentTransition(.numericText())
                }
                Divider().frame(height: 40)
                Button(action: onShowRanking) {
                    kpi(label: "团队排名", chevron: true) {
                        HStack(alignment: .firstTextBaseline, spacing: 2) {
                            Text(TeamCardLogic.rankText(rank))
                                .font(rank == .notParticipating ? .headline : nil)
                                .foregroundStyle(rank == .notParticipating ? .secondary : .primary)
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(TeamRowButtonStyle())
                .accessibilityLabel(TeamCardLogic.rankAccessibilityLabel(rank))
                Divider().frame(height: 40)
                kpi(label: "成员") {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text("\(team.members.count)")
                        Text("/\(TeamHomeLayout.memberLimit)").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                    }
                }
            }
            Divider()
            HStack(spacing: 10) {
                Text("团队代码").font(.subheadline).foregroundStyle(.secondary)
                Text(info.teamCode)
                    .font(.system(.body, design: .monospaced).weight(.semibold))
                    .textSelection(.enabled)
                Spacer()
                Button(action: onCopyCode) {
                    Label("复制", systemImage: "doc.on.doc")
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 10)
                        .frame(minHeight: 30)
                        .background(theme.softTintColor(for: colorScheme), in: .capsule)
                        .foregroundStyle(theme.primaryColor(for: colorScheme))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("复制团队代码")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .frame(maxWidth: .infinity)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(.rect(cornerRadius: 20, style: .continuous))
    }

    private func kpi<Value: View>(label: String, chevron: Bool = false, @ViewBuilder value: () -> Value) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 2) {
                Text(label)
                if chevron { Image(systemName: "chevron.right").imageScale(.small) }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            value()
                .font(.title2.weight(.bold).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Pending

    private var pendingNotice: some View {
        TeamGroupedCard {
            Button(action: onShowPending) {
                HStack(spacing: 12) {
                    SettingsIconBadge(systemName: "person.badge.plus", color: SettingsBadgeColor.red)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(team.pendingMembers.count) 条加入申请待处理")
                            .font(.body)
                            .foregroundStyle(.primary)
                        Text(TeamHomeLogic.pendingSubtitle(team.pendingMembers))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 56)
            }
            .buttonStyle(TeamRowButtonStyle())
            .accessibilityElement(children: .combine)
        }
    }
}

enum TeamHomeLayout {
    static let memberLimit = 20
}
