//
//  TeamBulletinTab.swift
//  chafenqi
//
//  T9 bulletin board: compose row, pinned group, all posts. The post menu only offers what the
//  current user may do (see `TeamBulletinLogic.actions`).
//

import SwiftUI

struct TeamBulletinTab: View {
    let team: TeamInfo
    let me: TeamMember?
    let myUserId: Int
    let myName: String
    let theme: SongGameTheme
    let onCompose: () -> Void
    let onAction: (TeamBulletinLogic.Action, TeamBulletinLogic.Post) -> Void

    var body: some View {
        let layout = TeamBulletinLogic.layout(team.bulletinBoard, pinnedId: team.info.pinnedMessageId, members: team.members)
        // No container and no modifier around these views: the rows must stay direct children of the
        // parent `LazyVStack` so only the visible posts are built. Each row carries its own margin.
        composeRow
        if let pinned = layout.pinned {
            TeamSectionTitle(text: "置顶").padding(.horizontal, 16)
            postRow(pinned, isPinned: true).teamGroupedRow(index: 0, count: 1)
        }
        if let title = layout.restTitle {
            TeamSectionTitle(text: title).padding(.horizontal, 16)
        }
        if layout.showsEmptyState {
            TeamGroupedCard {
                ContentUnavailableView(
                    "还没有留言", systemImage: "message",
                    description: Text("约拼机、分享手元，都可以写在这里。"))
                    .padding(.vertical, 12)
            }
            .padding(.horizontal, 16)
        } else {
            ForEach(Array(layout.rest.enumerated()), id: \.element.entry.id) { index, post in
                postRow(post, isPinned: false)
                    .teamGroupedRow(index: index, count: layout.rest.count)
            }
        }
    }

    private var composeRow: some View {
        TeamGroupedCard {
            Button(action: onCompose) {
                HStack(spacing: 12) {
                    if let me {
                        TeamAvatarView(member: me, size: 32)
                    } else {
                        TeamAvatarView(urlString: "", nickname: myName, userId: myUserId, size: 32)
                    }
                    Text("给队友留言…")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "square.and.pencil")
                        .foregroundStyle(theme.primaryColor(for: colorScheme))
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 52)
            }
            .buttonStyle(TeamRowButtonStyle())
            .teamDebugID("team.post")
        }
        .padding(.horizontal, 16)
        .padding(.top, 2)
    }

    @Environment(\.colorScheme) private var colorScheme

    private func postRow(_ post: TeamBulletinLogic.Post, isPinned: Bool) -> some View {
        let actions = TeamBulletinLogic.actions(
            userId: myUserId, authorId: post.entry.userId,
            leaderUserId: team.info.leaderUserId, isPinned: isPinned)
        return TeamPostRow(
            post: post, isLeader: post.entry.userId == team.info.leaderUserId,
            isMine: post.entry.userId == myUserId, theme: theme, actions: actions,
            onAction: { onAction($0, post) })
    }
}

struct TeamPostRow: View {
    let post: TeamBulletinLogic.Post
    let isLeader: Bool
    let isMine: Bool
    let theme: SongGameTheme
    let actions: [TeamBulletinLogic.Action]
    let onAction: (TeamBulletinLogic.Action) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                if let member = post.member {
                    TeamAvatarView(member: member, size: 36)
                } else {
                    TeamAvatarView(urlString: "", nickname: "", userId: post.entry.userId, size: 36, departed: true)
                }
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text(post.authorName)
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(post.member == nil ? Color.secondary : Color.primary)
                            .lineLimit(1)
                        if isLeader && post.member != nil { TeamRoleTag(kind: .leader, theme: theme) }
                        if isMine { TeamRoleTag(kind: .me, theme: theme) }
                    }
                    Text(TeamHomeLogic.dayTimeText(timestamp: post.entry.timestamp, now: .now, timeZone: .current))
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Menu {
                    menuItems
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .accessibilityLabel("留言操作")
            }
            TeamExpandableText(text: post.entry.content, lineLimit: 5, font: .body, color: .primary)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .contextMenu { menuItems }
    }

    @ViewBuilder
    private var menuItems: some View {
        ForEach(actions, id: \.self) { action in
            switch action {
            case .copy:
                Button("复制文字", systemImage: "doc.on.doc") { onAction(.copy) }
            case .pin:
                Button("置顶", systemImage: "pin") { onAction(.pin) }
            case .unpin:
                Button("取消置顶", systemImage: "pin.slash") { onAction(.unpin) }
            case .delete:
                Button("删除", systemImage: "trash", role: .destructive) { onAction(.delete) }
            }
        }
    }
}
