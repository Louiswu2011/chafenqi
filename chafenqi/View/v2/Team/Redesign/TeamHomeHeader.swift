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
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// 26pt at the default size; scales with Dynamic Type like a title.
    @ScaledMetric(relativeTo: .title) private var titleSize: CGFloat = 26

    let team: TeamInfo
    let rank: TeamCardLogic.RankDisplay
    let theme: SongGameTheme
    let isLeader: Bool
    let onShowMembers: () -> Void
    let onShowRanking: () -> Void
    let onShowPending: () -> Void
    let onCopyCode: () -> Void
    /// Bottom edge of the navigation bar in global coordinates (the scroll container's top);
    /// the inline nav title fades in as the card title scrolls under the bar.
    let barBottom: CGFloat
    @Binding var navTitleOpacity: Double

    private var info: TeamBasicInfo { team.info }
    private var leader: TeamMember? { team.members.first { $0.userId == info.leaderUserId } }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(info.displayName)
                .font(.system(size: titleSize, weight: .bold))
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 4 : 2)
                .minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
                .onGeometryChange(for: Double.self) { proxy in
                    TeamHomeLogic.quantizedNavTitleOpacity(
                        titleMaxY: proxy.frame(in: .global).maxY, barBottom: barBottom)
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
        // Long style / leader names stack at accessibility sizes instead of truncating side by side.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 6))
        return layout {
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
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 10))
        return Button(action: onShowMembers) {
            layout {
                HStack(spacing: 4) {
                    HStack(spacing: -9) {
                        ForEach(row.shown) { member in
                            TeamAvatarView(member: member, size: 34)
                                .overlay { Circle().strokeBorder(Color(.systemGroupedBackground), lineWidth: 2.5) }
                        }
                    }
                    if row.overflow > 0 {
                        // Grows with the text so "+13" is never cut off.
                        Text("+\(row.overflow)")
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .fixedSize()
                            .padding(.horizontal, 6)
                            .frame(minWidth: 34, minHeight: 34)
                            .background(Color(.tertiarySystemFill), in: .capsule)
                    }
                }
                HStack(spacing: 10) {
                    Text("\(team.members.count) 名成员")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                    Spacer(minLength: 0)
                }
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
            kpiRow
            Divider()
            codeRow
                .padding(.horizontal, 16)
                .padding(.vertical, 2)
        }
        .frame(maxWidth: .infinity)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(.rect(cornerRadius: 20, style: .continuous))
    }

    /// Three KPIs side by side; at accessibility sizes they stack so every value stays whole.
    private var kpiRow: some View {
        let stacked = TeamLayoutLogic.stacksKPIs(for: dynamicTypeSize)
        let layout = stacked ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            kpi(label: "本月积分") {
                Text("\(info.currentActivityPoints)")
                    .contentTransition(.numericText())
            }
            Divider().frame(height: stacked ? nil : 40)
            Button(action: onShowRanking) {
                kpi(label: "团队排名", chevron: true) {
                    Text(TeamCardLogic.rankText(rank))
                        .font(rank == .notParticipating ? .headline : nil)
                        .foregroundStyle(rank == .notParticipating ? .secondary : .primary)
                }
                .contentShape(.rect)
            }
            .buttonStyle(TeamRowButtonStyle())
            .accessibilityLabel(TeamCardLogic.rankAccessibilityLabel(rank))
            Divider().frame(height: stacked ? nil : 40)
            kpi(label: "成员") {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("\(team.members.count)")
                    Text("/\(TeamHomeLayout.memberLimit)").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var codeRow: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                codeLabel
                codeText
                Spacer(minLength: 0)
                copyButton
            }
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    codeLabel
                    Spacer(minLength: 0)
                }
                codeText
                copyButton.frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var codeLabel: some View {
        Text("团队代码").font(.subheadline).foregroundStyle(.secondary)
    }

    private var codeText: some View {
        Text(info.teamCode)
            .font(.system(.body, design: .monospaced).weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .textSelection(.enabled)
    }

    /// 30pt pill inside a 44pt tap area.
    private var copyButton: some View {
        Button(action: onCopyCode) {
            Label("复制", systemImage: "doc.on.doc")
                .font(.footnote.weight(.semibold))
                .lineLimit(1)
                .padding(.horizontal, 10)
                .frame(minHeight: 30)
                .background(theme.softTintColor(for: colorScheme), in: .capsule)
                .foregroundStyle(theme.primaryColor(for: colorScheme))
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("复制团队代码")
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
