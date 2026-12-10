//
//  TeamLeaderboardPage.swift
//  chafenqi
//
//  Created by Louis Wu on 2025/01/03.
//
//  T14 team leaderboard: season card, this/last month, floating "my team" bar.
//

import SwiftUI

struct TeamLeaderboardPage: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ObservedObject var team: CFQTeam
    @ObservedObject var user: CFQNUser

    @State private var scope: TeamLeaderboardScope = .thisMonth
    @State private var showHelp = false
    @State private var previewTeam: TeamBasicInfo?
    @State private var viewport = TeamViewport()
    /// Whether the user's own team row is completely on screen. Only this Boolean is written while
    /// scrolling; the row maps its frame to it (see `TeamFloatingBar.isRowFullyVisible`).
    @State private var mineFullyVisible = false
    /// Measured height of the floating bar; the scroll content leaves exactly this much room.
    @State private var dockHeight: CGFloat = 0

    private var theme: SongGameTheme { SongGameTheme(currentMode: user.currentMode) }
    private var isJoined: Bool { team.currentTeamId != nil && !team.current.info.displayName.isEmpty }
    /// Sorted once per list change in `CFQTeam.listSnapshot`, not in `body`.
    private var entries: [TeamLeaderboardLogic.Entry] { team.listSnapshot.entries(for: scope) }

    private func isMine(_ entry: TeamLeaderboardLogic.Entry) -> Bool {
        isJoined && entry.team.id == team.currentTeamId
    }

    var body: some View {
        let entries = self.entries
        let mine = entries.first(where: isMine)
        let showDock = mine != nil && !mineFullyVisible
        // Nav bar bottom to the bar's measured top (viewport bottom while the bar is hidden).
        let bounds = TeamFloatingBar.visibleBounds(
            viewportTop: viewport.top, viewportBottom: viewport.bottom, pinnedHeaderHeight: nil,
            barHeight: dockHeight, barShown: showDock)

        ScrollViewReader { scrollProxy in
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                seasonCard.padding(.horizontal, 16)
                Picker("赛季", selection: $scope) {
                    ForEach(TeamLeaderboardScope.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.top, 14)
                .padding(.horizontal, 16)
                .teamDebugID("team.leaderboard.scope")

                // A modifier on `list` would fold all rows into one view and defeat the lazy stack.
                Color.clear.frame(height: 14)
                list(entries, bounds: bounds)
            }
            .teamContentColumn()
            .padding(.bottom, TeamFloatingBar.bottomInset(
                barHeight: dockHeight, barShown: mine != nil, spacing: 24, hidden: 24))
        }
        .onGeometryChange(for: TeamViewport.self) { proxy in
            // The scroll container's visible extent on screen (the system bars are already excluded),
            // in the same global space the own row is measured in.
            let frame = proxy.frame(in: .global)
            return TeamViewport(top: frame.minY, bottom: frame.maxY)
        } action: { newValue in
            viewport = newValue
        }
        .background(Color(.systemGroupedBackground))
        .overlay(alignment: .bottom) {
            // The animation lives on the bar itself. Attached to the scroll view it also animated the
            // navigation bar's large title, whose geometry fed back into `showDock` (F4 freeze).
            ZStack {
                if showDock, let mine {
                    TeamLeaderboardDock(
                        entry: mine,
                        standing: TeamLeaderboardLogic.standing(of: mine.team.id, in: entries),
                        theme: theme) {
                        withAnimation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.86)) {
                            scrollProxy.scrollTo(mine.team.id, anchor: .center)
                        }
                    }
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { dockHeight = $0 }
                    .transition(.opacity)
                }
            }
            .animation(reduceMotion ? nil : .snappy, value: showDock)
        }
        }
        .sensoryFeedback(.selection, trigger: scope)
        .refreshable {
            await team.refresh(token: user.jwtToken, mode: user.currentMode).value
        }
        .task {
            if team.list.isEmpty && !team.isLoading { team.refresh(user: user) }
        }
        .navigationTitle("团队排行榜")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("积分规则", systemImage: "questionmark.circle") { showHelp = true }
            }
        }
        .sheet(isPresented: $showHelp) {
            TeamHelpSheet(kind: .leaderboard)
        }
        .sheet(item: $previewTeam) { info in
            TeamPreviewSheet(info: info, user: user, canApply: !isJoined)
        }
    }

    // MARK: Season card

    private var seasonCard: some View {
        let season = TeamSeason.make(scope: scope, now: .now, calendar: .current)
        return VStack(alignment: .leading, spacing: 0) {
            Text(season.title).font(.title3.weight(.bold))
            Text(season.subtitle)
                .font(.footnote.monospacedDigit())
                .foregroundStyle(.secondary)
                .padding(.top, 4)
            if season.daysLeft != nil {
                ProgressMeter(progress: season.progress, color: theme.primaryColor(for: colorScheme))
                    .padding(.top, 10)
            }
            if season.showsActivityBlock {
                Divider().padding(.top, 12)
                Label("本赛季暂无进行中的积分活动", systemImage: "flag")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.top, 12)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(.rect(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    // MARK: List

    @ViewBuilder
    private func list(_ entries: [TeamLeaderboardLogic.Entry], bounds: TeamViewport?) -> some View {
        if entries.isEmpty {
            if team.listLoadFailed && !team.isLoading {
                ContentUnavailableView {
                    Label("无法加载排行榜", systemImage: "wifi.exclamationmark")
                } description: {
                    Text("网络连接不稳定或服务器暂时不可用，请稍后重试。")
                } actions: {
                    Button("重试", systemImage: "arrow.clockwise") { team.refresh(user: user) }
                        .buttonStyle(.bordered)
                }
                .padding(.horizontal, 16)
            } else if team.isLoading {
                TeamGroupedCard {
                    ForEach(0..<6, id: \.self) { index in
                        if index > 0 { TeamRowDivider(inset: 72) }
                        HStack(spacing: 12) {
                            HomeShimmerBlock(width: 32, height: 22)
                            VStack(alignment: .leading, spacing: 7) {
                                HomeShimmerBlock(width: 130, height: 15)
                                HomeShimmerBlock(width: 200, height: 12)
                            }
                            Spacer()
                            HomeShimmerBlock(width: 44, height: 18)
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 66)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("正在加载排行榜")
                .padding(.horizontal, 16)
            } else {
                ContentUnavailableView("暂无团队", systemImage: "person.3")
                    .padding(.horizontal, 16)
            }
        } else {
            ForEach(Array(entries.enumerated()), id: \.element.team.id) { index, entry in
                row(entry, bounds: bounds)
                    .teamGroupedRow(index: index, count: entries.count, dividerInset: 72)
            }
        }
    }

    @ViewBuilder
    private func row(_ entry: TeamLeaderboardLogic.Entry, bounds: TeamViewport?) -> some View {
        let row = TeamLeaderboardRow(entry: entry, isMine: isMine(entry), theme: theme) {
            previewTeam = entry.team
        }
        if isMine(entry) {
            row.teamMineRowVisibility(bounds: bounds, fullyVisible: $mineFullyVisible)
        } else {
            row
        }
    }
}

/// 6pt rounded progress bar.
private struct ProgressMeter: View {
    let progress: Double
    let color: Color

    var body: some View {
        Capsule()
            .fill(Color(.tertiarySystemFill))
            .frame(height: 6)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule().fill(color).frame(width: proxy.size.width * min(max(progress, 0), 1))
                }
            }
            .accessibilityElement()
            .accessibilityLabel("赛季进度")
            .accessibilityValue("\(Int((progress * 100).rounded()))%")
    }
}
