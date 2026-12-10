//
//  TeamMembersTab.swift
//  chafenqi
//
//  T6 member list with a sort menu; tapping a row opens `TeamMemberSheet`.
//

import SwiftUI

struct TeamMembersTab: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let members: [TeamMember]
    let leaderUserId: Int
    let myUserId: Int
    let mode: Int
    let theme: SongGameTheme
    @Binding var sort: TeamMemberSort
    let onSelect: (TeamMember) -> Void

    /// Count and sort menu share a line; at accessibility sizes the menu moves below the count.
    private var headerLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout())
    }

    var body: some View {
        let sorted = sort.sorted(members, mode: mode)
        VStack(spacing: 0) {
            headerLayout {
                Text("\(members.count) 名成员")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .accessibilityAddTraits(.isHeader)
                if !dynamicTypeSize.isAccessibilitySize { Spacer() }
                Menu {
                    Picker("排序方式", selection: $sort) {
                        ForEach(TeamMemberSort.allCases) { Text($0.title).tag($0) }
                    }
                } label: {
                    Label("按\(sort.title)", systemImage: "chevron.up.chevron.down")
                        .labelStyle(TrailingIconLabelStyle())
                        .font(.footnote.weight(.medium))
                        .lineLimit(1)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(.rect)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 6)

            TeamGroupedCard {
                ForEach(Array(sorted.enumerated()), id: \.element.id) { index, member in
                    if index > 0 { TeamRowDivider(inset: 72) }
                    row(member)
                }
            }
        }
        .sensoryFeedback(.selection, trigger: sort)
    }

    private func row(_ member: TeamMember) -> some View {
        let stacked = TeamLayoutLogic.stacksRowValue(for: dynamicTypeSize)
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 12))
        return Button {
            onSelect(member)
        } label: {
            layout {
                HStack(spacing: 12) {
                    TeamAvatarView(member: member, size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        // Role tags drop below the name at accessibility sizes so the name keeps the width.
                        let nameLayout = stacked
                            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                            : AnyLayout(HStackLayout(spacing: 6))
                        nameLayout {
                            Text(member.nickname.transformingHalfwidthFullwidth())
                                .font(.callout.weight(.semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(stacked ? 3 : 1)
                            HStack(spacing: 6) {
                                if member.userId == leaderUserId { TeamRoleTag(kind: .leader, theme: theme) }
                                if member.userId == myUserId { TeamRoleTag(kind: .me, theme: theme) }
                            }
                        }
                        if !member.trophy.isEmpty {
                            Text(member.trophy)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .lineLimit(stacked ? 2 : 1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                VStack(alignment: stacked ? .leading : .trailing, spacing: 1) {
                    Text(sort.valueText(for: member, mode: mode, now: .now) + sort.unit)
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .contentTransition(.numericText())
                    if let caption = sort.caption(for: member, mode: mode) {
                        Text(caption)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.leading, stacked ? 56 : 0)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, stacked ? 10 : 0)
            .frame(minHeight: 64)
        }
        .buttonStyle(TeamRowButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("查看成员资料")
    }
}

/// Label with the icon after the title.
private struct TrailingIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 3) {
            configuration.title
            configuration.icon.imageScale(.small)
        }
    }
}
