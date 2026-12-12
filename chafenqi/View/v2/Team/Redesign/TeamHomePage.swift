//
//  TeamHomePage.swift
//  chafenqi
//
//  T4 team home: name card, sticky segmented control and the four tabs (members, activity,
//  course challenge, bulletin board), plus the "..." menu, leave confirmation and the floating
//  "mine" bar of the course ranking.
//

import SwiftUI
import AlertToast

enum TeamHomeRoute: Hashable {
    case manage, pending, leaderboard, courseSetting
}

struct TeamHomePage: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ObservedObject var team: CFQTeam
    @ObservedObject var user: CFQNUser

    @State private var tab: TeamHomeTab = .members
    @State private var memberSort: TeamMemberSort = .contribution
    @State private var route: TeamHomeRoute?
    @State private var selectedMember: TeamMember?
    @State private var showHelp = false
    @State private var showLeaveConfirm = false
    @State private var showPostSheet = false
    @State private var showDeleteConfirm = false
    @State private var postToDelete: TeamBulletinLogic.Post?
    @State private var copyCount = 0

    @State private var viewport = TeamViewport()
    @State private var segmentHeight: CGFloat = 0
    /// Whether the segmented bar is stuck under the navigation bar (only this Boolean is written while scrolling).
    @State private var segmentPinned = false
    /// Measured height of the floating course bar; the scroll content leaves exactly this much room.
    @State private var dockHeight: CGFloat = 0
    /// Whether the user's course row is completely visible; the row writes only this Boolean.
    @State private var mineFullyVisible = false
    @State private var navTitleOpacity: Double = 0
    /// Bumped by the floating bar; the scroll view (which owns the proxy) scrolls to the own row.
    @State private var scrollToMineTick = 0

    private static let tabAnchor = "teamHomeTabAnchor"

    private var current: TeamInfo { team.current }
    private var info: TeamBasicInfo { current.info }
    private var theme: SongGameTheme { SongGameTheme(currentMode: user.currentMode) }
    private var isLeader: Bool { user.userId == info.leaderUserId }
    private var me: TeamMember? { current.members.first { $0.userId == user.userId } }

    private func showCourseDock(standing: TeamCourseLogic.Standing) -> Bool {
        TeamCourseLogic.showsDock(
            isCourseTab: tab == .course, hasCourse: !info.courseName.isEmpty, standing: standing,
            mineFullyVisible: mineFullyVisible)
    }

    var body: some View {
        // Evaluated once per render instead of once per use.
        let courseRanking = team.currentSnapshot.courseRanking
        let courseStanding = TeamCourseLogic.standing(of: user.userId, ranking: courseRanking)
        let showCourseDock = showCourseDock(standing: courseStanding)
        // Pinned segment bottom to the bar's measured top (viewport bottom while the bar is hidden).
        let courseBounds = TeamFloatingBar.visibleBounds(
            viewportTop: viewport.top, viewportBottom: viewport.bottom, pinnedHeaderHeight: segmentHeight,
            barHeight: dockHeight, barShown: showCourseDock)
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0, pinnedViews: [.sectionHeaders]) {
                    TeamHomeHeader(
                        team: current, rank: TeamCardLogic.rankDisplay(of: info.id, entries: team.listSnapshot.thisMonth),
                        theme: theme, isLeader: isLeader,
                        onShowMembers: { showMembers(proxy) },
                        onShowRanking: { route = .leaderboard },
                        onShowPending: { route = .pending },
                        onCopyCode: copyCode,
                        barBottom: viewport.top,
                        navTitleOpacity: $navTitleOpacity)
                    Color.clear.frame(height: 0).id(Self.tabAnchor)
                    Section {
                        // Rows of the activity and bulletin tabs are direct children of the lazy stack:
                        // no modifier may wrap `tabContent(courseBounds:)`, or its rows would be built all at once.
                        Color.clear.frame(height: 4)
                        tabContent(courseBounds: courseBounds)
                        Color.clear.frame(height: TeamFloatingBar.bottomInset(
                            barHeight: dockHeight, barShown: showCourseDock, spacing: 28, hidden: 28))
                    } header: {
                        TeamSegmentedBar(selection: $tab)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 4)
                            .teamPinnedBarBackground(pinned: segmentPinned)
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { segmentHeight = $0 }
                            .onGeometryChange(for: Bool.self) { [barBottom = viewport.top] proxy in
                                TeamHomeLogic.isSegmentPinned(
                                    segmentTop: proxy.frame(in: .global).minY,
                                    segmentHeight: proxy.size.height, barBottom: barBottom)
                            } action: { segmentPinned = $0 }
                    }
                }
                // Card, segmented control and rows share one centered column on iPad.
                .teamContentColumn()
            }
            .onChange(of: scrollToMineTick) {
                withAnimation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.86)) {
                    proxy.scrollTo(user.userId, anchor: .center)
                }
            }
        }
        .onGeometryChange(for: TeamViewport.self) { proxy in
            // The scroll container's visible extent on screen (the system bars are already excluded),
            // in the same global space the own row is measured in.
            let frame = proxy.frame(in: .global)
            return TeamViewport(top: frame.minY, bottom: frame.maxY)
        } action: { newValue in
            viewport = newValue
        }
        .background { pageBackground }
        .overlay(alignment: .bottom) {
            // Animation scoped to the bar: on the scroll view it also animated the large title (see F4).
            ZStack {
                if showCourseDock {
                    TeamCourseDock(
                        standing: courseStanding, records: current.courseRecords,
                        userId: user.userId, mode: user.currentMode, theme: theme) {
                        scrollToMineTick += 1
                    }
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { dockHeight = $0 }
                    .transition(.opacity)
                }
            }
            .animation(reduceMotion ? nil : .snappy, value: showCourseDock)
        }
        .refreshable {
            await team.refresh(token: user.jwtToken, mode: user.currentMode).value
        }
        .sensoryFeedback(.success, trigger: copyCount)
        .navigationTitle(info.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(info.displayName)
                    .font(.headline)
                    .lineLimit(1)
                    .opacity(navTitleOpacity)
                    .accessibilityHidden(navTitleOpacity < 0.5)
            }
            ToolbarItem(placement: .topBarTrailing) { menu }
        }
        .navigationDestination(item: $route) { route in
            switch route {
            case .manage: TeamManagePage(team: team, user: user, popToHome: { self.route = nil })
            case .pending: TeamPendingPage(team: team, user: user)
            case .leaderboard: TeamLeaderboardPage(team: team, user: user)
            case .courseSetting: TeamCourseSettingPage(team: team, user: user)
            }
        }
        .sheet(isPresented: $showHelp) { TeamHelpSheet() }
        .sheet(isPresented: $showPostSheet) { TeamPostSheet(team: team, user: user) }
        .sheet(item: $selectedMember) { member in
            TeamMemberSheet(
                member: member, members: current.members, leaderUserId: info.leaderUserId,
                myUserId: user.userId, mode: user.currentMode)
        }
        .alert("退出「\(info.displayName)」？", isPresented: $showLeaveConfirm) {
            Button("取消", role: .cancel) {}
            Button("退出", role: .destructive, action: leaveTeam)
        } message: {
            Text("退出后贡献积分不会保留，需要重新申请才能加入。")
        }
        .alert("删除这条留言？", isPresented: $showDeleteConfirm, presenting: postToDelete) { post in
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) { delete(post) }
        } message: { post in
            Text(TeamBulletinLogic.deleteMessage(authorName: post.authorName, isOwn: post.entry.userId == user.userId))
        }
    }

    // MARK: Background

    private var pageBackground: some View {
        ZStack(alignment: .top) {
            Color(.systemGroupedBackground)
            LinearGradient(
                colors: [theme.softTintColor(for: colorScheme), theme.softTintColor(for: colorScheme).opacity(0)],
                startPoint: .top, endPoint: .bottom)
            .frame(height: 360)
        }
        .ignoresSafeArea()
    }

    // MARK: Menu

    private var menu: some View {
        Menu {
            ForEach(TeamHomeLogic.menuItems(isLeader: isLeader), id: \.self) { item in
                switch item {
                case .copyCode:
                    Button("复制团队代码", systemImage: "doc.on.doc", action: copyCode)
                case .leaderboard:
                    Button("团队排行榜", systemImage: "chart.bar") { route = .leaderboard }
                case .manage:
                    Button("团队管理", systemImage: "gearshape") { route = .manage }
                case .pending:
                    Button(
                        current.pendingMembers.isEmpty ? "加入申请" : "加入申请（\(current.pendingMembers.count)）",
                        systemImage: "person.badge.plus") { route = .pending }
                case .help:
                    Button("团队帮助", systemImage: "questionmark.circle") { showHelp = true }
                case .leave:
                    Button("退出团队…", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                        showLeaveConfirm = true
                    }
                }
            }
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .accessibilityLabel("更多")
        .teamDebugID("team.more")
    }

    // MARK: Tabs

    @ViewBuilder
    private func tabContent(courseBounds: TeamViewport?) -> some View {
        switch tab {
        case .members:
            TeamMembersTab(
                members: current.members, leaderUserId: info.leaderUserId, myUserId: user.userId,
                mode: user.currentMode, theme: theme, sort: $memberSort, onSelect: { selectedMember = $0 })
                .padding(.horizontal, 16)
        case .activity:
            TeamActivityTab(groups: team.currentSnapshot.activityGroups)
        case .course:
            TeamCourseTab(
                team: current, ranking: team.currentSnapshot.courseRanking, user: user, theme: theme, isLeader: isLeader,
                visibleBounds: courseBounds,
                mineFullyVisible: $mineFullyVisible,
                onSetupCourse: { route = .courseSetting })
                .padding(.horizontal, 16)
        case .bulletin:
            TeamBulletinTab(
                team: current, me: me, myUserId: user.userId,
                myName: me?.nickname.transformingHalfwidthFullwidth() ?? user.username, theme: theme,
                onCompose: { showPostSheet = true }, onAction: handle)
        }
    }

    private func showMembers(_ proxy: ScrollViewProxy) {
        withAnimation(reduceMotion ? nil : .snappy) {
            tab = .members
            proxy.scrollTo(Self.tabAnchor, anchor: .top)
        }
    }

    // MARK: Actions

    private func copyCode() {
        UIPasteboard.general.string = info.teamCode
        copyCount += 1
        AlertToastModel.shared.toast = AlertToast(
            displayMode: .hud, type: .complete(.green), title: "已复制团队代码", subTitle: info.teamCode)
    }

    private func leaveTeam() {
        let token = user.jwtToken, game = user.currentMode, teamId = info.id
        Task {
            let result = await CFQTeamServer.leaveTeam(authToken: token, game: game, teamId: teamId)
            if result.isEmpty {
                AlertToastModel.shared.toast = AlertToast(displayMode: .hud, type: .complete(.green), title: "已退出团队")
                team.refresh(user: user)
            } else {
                AlertToastModel.shared.toast = AlertToast(displayMode: .hud, type: .error(.red), title: "退出失败", subTitle: result)
            }
        }
    }

    private func handle(_ action: TeamBulletinLogic.Action, _ post: TeamBulletinLogic.Post) {
        switch action {
        case .copy:
            UIPasteboard.general.string = post.entry.content
            copyCount += 1
            AlertToastModel.shared.toast = AlertToast(displayMode: .hud, type: .complete(.green), title: "已复制")
        case .pin:
            pin(post.entry.id)
        case .unpin:
            unpin()
        case .delete:
            postToDelete = post
            showDeleteConfirm = true
        }
    }

    private func pin(_ id: Int) {
        let token = user.jwtToken, game = user.currentMode, teamId = info.id
        Task {
            let result = await CFQTeamServer.adminSetPinnedMessage(
                authToken: token, game: game, teamId: teamId, pinnedMessageId: id)
            finish(result, success: "已置顶", failure: "置顶失败")
        }
    }

    private func unpin() {
        let token = user.jwtToken, game = user.currentMode, teamId = info.id
        Task {
            let result = await CFQTeamServer.adminResetPinnedMessage(authToken: token, game: game, teamId: teamId)
            finish(result, success: "已取消置顶", failure: "取消置顶失败")
        }
    }

    private func delete(_ post: TeamBulletinLogic.Post) {
        let token = user.jwtToken, game = user.currentMode, teamId = info.id
        let wasPinned = info.pinnedMessageId == post.entry.id
        Task {
            if wasPinned {
                _ = await CFQTeamServer.adminResetPinnedMessage(authToken: token, game: game, teamId: teamId)
            }
            let result = await CFQTeamServer.deleteTeamBulletinBoardEntry(
                authToken: token, game: game, teamId: teamId, entryId: post.entry.id)
            finish(result, success: "已删除留言", failure: "删除失败")
        }
    }

    private func finish(_ result: TeamActionResult, success: String, failure: String) {
        switch result {
        case .success:
            AlertToastModel.shared.toast = AlertToast(displayMode: .hud, type: .complete(.green), title: success)
            team.refresh(user: user)
        case .failure(let reason):
            AlertToastModel.shared.toast = AlertToast(displayMode: .hud, type: .error(.red), title: failure, subTitle: reason)
        }
    }
}
