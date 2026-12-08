//
//  TeamActivityTab.swift
//  chafenqi
//
//  T7 activity timeline grouped by day. Members that left the team keep their entries.
//

import SwiftUI

struct TeamActivityTab: View {
    let activities: [TeamActivity]
    let members: [TeamMember]

    var body: some View {
        let groups = TeamActivityLogic.groups(activities, members: members, now: .now, timeZone: .current)
        // Rows are direct children of the parent `LazyVStack` (no container, no modifier around them),
        // so a long history is built on demand. Each row draws its own slice of the day card.
        if groups.isEmpty {
            ContentUnavailableView("暂无动态", systemImage: "clock", description: Text("成员加入、离开和组曲更新会显示在这里。"))
                .padding(.top, 24)
        } else {
            ForEach(Array(groups.enumerated()), id: \.element.title) { groupIndex, group in
                Text(group.title)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 32)
                    .padding(.top, groupIndex == 0 ? 0 : 22)
                    .padding(.bottom, 7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                ForEach(Array(group.rows.enumerated()), id: \.element.activity.id) { index, row in
                    TeamActivityRow(row: row)
                        .teamGroupedRow(index: index, count: group.rows.count, dividerInset: 64)
                }
            }
        }
    }
}

struct TeamActivityRow: View {
    let row: TeamActivityLogic.Row

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            avatar
            Self.activityText(nickname: name, activity: row.activity.activity.transformingHalfwidthFullwidth())
                .font(.subheadline)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(row.timeText)
                .font(.footnote.monospacedDigit())
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .frame(minHeight: 56, alignment: .top)
        .accessibilityElement(children: .combine)
    }

    /// Nickname and activity are user content: always literal text, never Markdown.
    static func activityText(nickname: String, activity: String) -> Text {
        Text(verbatim: nickname).bold() + Text(verbatim: " " + activity)
    }

    private var name: String {
        row.member == nil ? row.authorName : row.authorName.transformingHalfwidthFullwidth()
    }

    private var avatar: some View {
        ZStack(alignment: .bottomTrailing) {
            if let member = row.member {
                TeamAvatarView(member: member, size: 36)
            } else {
                TeamAvatarView(urlString: "", nickname: "", userId: row.activity.userId, size: 36, departed: true)
            }
            Image(systemName: row.category.systemImage)
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 18, height: 18)
                .background(row.category.tint, in: .circle)
                .overlay { Circle().strokeBorder(Color(.secondarySystemGroupedBackground), lineWidth: 1.5) }
                .offset(x: 4, y: 4)
        }
        .frame(width: 36, height: 36)
    }
}

extension TeamActivityCategory {
    var systemImage: String {
        switch self {
        case .join: "person.badge.plus"
        case .leave: "rectangle.portrait.and.arrow.right"
        case .course: "list.bullet.rectangle"
        case .pinned: "pin.fill"
        case .profile: "pencil"
        case .other: "bell.fill"
        }
    }

    var tint: Color {
        switch self {
        case .join: Color(.systemGreen)
        case .leave, .profile, .other: Color(.systemGray)
        case .course: Color(.systemIndigo)
        case .pinned: Color(.systemOrange)
        }
    }
}
