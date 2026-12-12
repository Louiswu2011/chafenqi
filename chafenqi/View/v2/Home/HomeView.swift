//
//  HomeView.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/5/7.
//

import SwiftUI
import AlertToast
import OneSignal
import WidgetKit
import Inject

struct HomeView: View {
    private struct ActiveRefresh {
        let id: UUID
        let session: UUID
        let task: Task<Void, Never>
        let showsProgress: Bool
    }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ObserveInjection var inject
    @ObservedObject var user: CFQNUser
    var refreshToken: Int = 0
    var onSwitchTab: ((RootTab) -> Void)? = nil
    @ObservedObject var alertToast = AlertToastModel.shared

    @StateObject var team = CFQTeam()

    @AppStorage("settingsHomeArrangement") var homeArrangement = "最近动态|Rating分析|出勤记录|排行榜"
    @AppStorage("CFQUsername") var username = ""

    @State private var activeRefresh: ActiveRefresh?
    @State var dismissed = false
    @State private var attendanceReminder: HomeAttendanceReminder?
    @State var firstLaunch = true
    @State private var refreshButtonFrame: CGRect = .zero
    @State private var containerFrame: CGRect = .zero

    private var isMaimai: Bool {
        user.currentMode == 1
    }

    private var theme: SongGameTheme {
        SongGameTheme(isMaimai: isMaimai)
    }

    private var isButtonRefreshing: Bool {
        activeRefresh?.showsProgress == true
    }

    /// iOS 26 would wrap the item in a system glass background and clamp its width, which clips the game name;
    /// the custom capsule below already provides the background, so the shared one is hidden there.
    @ToolbarContentBuilder
    private var gameSwitcherToolbarItem: some ToolbarContent {
        if #available(iOS 26, *) {
            switcherItem.sharedBackgroundVisibility(.hidden)
        } else {
            switcherItem
        }
    }

    private var switcherItem: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button(action: switchGame) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(theme.primaryColor(for: colorScheme))
                        .frame(width: 7, height: 7)

                    Text(isMaimai ? "舞萌 DX" : "中二节奏")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)

                    Image(systemName: "arrow.left.arrow.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(.regularMaterial, in: Capsule())
                .overlay {
                    Capsule()
                        .strokeBorder(Color(.separator).opacity(0.45), lineWidth: 0.5)
                }
                .fixedSize()
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .fixedSize()
            .sensoryFeedback(.selection, trigger: user.currentMode)
            #if DEBUG
            .accessibilityIdentifier("home.switchGame")
            #endif
        }
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color(.systemGroupedBackground)
                .ignoresSafeArea()
                .background {
                    GeometryReader { proxy in
                        let frame = proxy.frame(in: .global)
                        Color.clear
                            .onAppear { containerFrame = frame }
                            .onChange(of: frame) { _, newFrame in
                                containerFrame = newFrame
                            }
                    }
                    .ignoresSafeArea()
                }

            if user.didLogin {
                ScrollView {
                    VStack(spacing: 0) {
                        HomeNameplate(user: user)
                            .padding(.bottom, 12)

                        if shouldShowUtilityStack {
                            utilityStack
                                .padding(.bottom, 18)
                        }

                        VStack(spacing: 20) {
                            ForEach(HomeModuleRow.rows(from: homeArrangement)) { module in
                                moduleView(for: module)
                            }
                        }
                    }
                    .frame(maxWidth: horizontalSizeClass == .regular ? 680 : .infinity)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .padding(.bottom, 24)
                    .ambientHeaderFollowingScroll(height: 300) { headerHeight in
                        HomeAmbientHeaderBackground(
                            isMaimai: isMaimai,
                            useVersionTheme: user.homeUseCurrentVersionTheme,
                            height: headerHeight
                        )
                    }
                }
                .scrollIndicators(.hidden)
                .refreshable {
                    await refresh(showsProgress: false)
                }
            }
        }
        .overlay(alignment: .topTrailing) {
            let pillLayout = HomeRefreshPillAnchorLayout.resolve(
                buttonFrame: refreshButtonFrame,
                containerFrame: containerFrame
            )
            if !pillLayout.isAnchored {
                refreshPillContainer(layout: pillLayout)
            }
        }
        .overlay(alignment: .topTrailing) {
            let pillLayout = HomeRefreshPillAnchorLayout.resolve(
                buttonFrame: refreshButtonFrame,
                containerFrame: containerFrame
            )
            if pillLayout.isAnchored {
                refreshPillContainer(layout: pillLayout)
                    .ignoresSafeArea(edges: .top)
            }
        }
        .navigationTitle("主页")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            gameSwitcherToolbarItem

            if user.shouldShowRefreshButton {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await refresh(showsProgress: true) }
                    } label: {
                        HomeRefreshToolbarIcon(
                            isRefreshing: isButtonRefreshing,
                            reduceMotion: reduceMotion
                        )
                        .background {
                            GeometryReader { proxy in
                                let frame = proxy.frame(in: .global)
                                Color.clear
                                    .onAppear { refreshButtonFrame = frame }
                                    .onChange(of: frame) { _, newFrame in
                                        refreshButtonFrame = newFrame
                                    }
                            }
                        }
                    }
                    .disabled(activeRefresh != nil)
                    #if DEBUG
                    .accessibilityIdentifier("home.refresh")
                    #endif
                }
            }

            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    Settings(user: user)
                } label: {
                    Image(systemName: "gearshape")
                        .font(.body.weight(.medium))
                }
                #if DEBUG
                .accessibilityIdentifier("home.settings")
                #endif
            }
        }
        .onAppear {
            if firstLaunch {
                // Prevent leaderboard missing
                if homeArrangement.components(separatedBy: "|").count < 4 {
                    homeArrangement = "最近动态|Rating分析|出勤记录|排行榜"
                }
            }
        }
        .task {
            guard firstLaunch else { return }
            await checkVersion()
            // Cancelled (view went away): leave firstLaunch set so the next appearance retries.
            guard !Task.isCancelled else { return }
            syncToWidget()

            loadDays()
            team.refresh(user: user)
            OneSignal.setExternalUserId(user.username)
            firstLaunch = false
        }
        .onChange(of: refreshToken) { _, _ in
            Task { await refresh(showsProgress: true) }
        }
        .onChange(of: user.sessionID) { _, session in
            if let activeRefresh, activeRefresh.session != session {
                cancelRefresh()
            }
        }
        .onDisappear(perform: cancelRefresh)
        .toast(isPresenting: $alertToast.show, duration: 1, tapToDismiss: true) {
            alertToast.toast
        }
        .alert(isPresented: $alertToast.alertShow) {
            alertToast.alert
        }
        .enableInjection()
    }

    @ViewBuilder
    private func refreshPillContainer(layout: HomeRefreshPillAnchorLayout) -> some View {
        ZStack(alignment: .topTrailing) {
            if isButtonRefreshing {
                HomeRefreshPill(prompt: user.loadPrompt, isMaimai: isMaimai)
                    .padding(.top, layout.topOffset)
                    .padding(.trailing, layout.trailingPadding)
                    .padding(.leading, 16)
                    .transition(
                        reduceMotion
                            ? .opacity
                            : .scale(scale: 0.92, anchor: .topTrailing).combined(with: .opacity)
                    )
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: isButtonRefreshing)
        .allowsHitTesting(false)
    }

    private var shouldShowReminderStrip: Bool {
        attendanceReminder != nil && user.showDaysSinceLastPlayed
    }

    private var shouldShowUtilityStack: Bool {
        shouldShowReminderStrip || !user.hideTeamEntry
    }

    @ViewBuilder
    private var utilityStack: some View {
        VStack(spacing: 10) {
            if shouldShowReminderStrip, let attendanceReminder {
                HomeAttendanceReminderStrip(reminder: attendanceReminder)
            }
            if !user.hideTeamEntry {
                HomeTeam(team: team, user: user)
            }
        }
    }

    @ViewBuilder
    private func moduleView(for module: HomeModuleRow) -> some View {
        switch module.name {
        case "最近动态":
            HomeRecent(user: user, onSwitchTab: onSwitchTab)
        case "Rating分析":
            HomeRating(user: user)
        case "出勤记录":
            HomeDelta(user: user, onSwitchTab: onSwitchTab)
        case "排行榜":
            HomeLeaderboard(user: user, onSwitchTab: onSwitchTab)
        default:
            EmptyView()
        }
    }

    private func switchGame() {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
            user.currentMode.toggle()
            team.refresh(user: user)
        }
    }

    private func refresh(showsProgress: Bool = true) async {
        guard user.didLogin, !Task.isCancelled else { return }
        let session = user.sessionID
        let refresh = if let activeRefresh, activeRefresh.session == session {
            activeRefresh
        } else {
            startRefresh(session: session, showsProgress: showsProgress)
        }

        // The homepage owns the work even if SwiftUI cancels its refresh action.
        await refresh.task.value
    }

    private func startRefresh(session: UUID, showsProgress: Bool) -> ActiveRefresh {
        cancelRefresh()
        let refreshID = UUID()
        let task = Task {
            await performRefresh(session: session, id: refreshID)
        }
        let refresh = ActiveRefresh(id: refreshID, session: session, task: task, showsProgress: showsProgress)
        activeRefresh = refresh
        return refresh
    }

    private func cancelRefresh() {
        activeRefresh?.task.cancel()
        activeRefresh = nil
    }

    private func performRefresh(session: UUID, id: UUID) async {
        defer {
            if activeRefresh?.id == id {
                activeRefresh = nil
            }
        }
        guard !Task.isCancelled, user.sessionID == session else { return }

        do {
            try await user.refresh()
            guard !Task.isCancelled, user.sessionID == session else { return }
            loadDays()
            team.refresh(user: user)
            syncToWidget()
        } catch CFQNUserError.StaleRequest {
            print("[HomeView] Refresh superseded, ignoring.")
        } catch {
            guard !Task.isCancelled, user.sessionID == session, activeRefresh?.id == id else { return }
            print("[HomeView] Error refreshing record for", user.username, error)
            alertToast.toast = AlertToast(
                displayMode: .hud, type: .error(.red), title: "加载出错",
                subTitle: error.localizedDescription)
        }
    }

    func syncToWidget() {
        Task {
            do {
                try await user.syncWidget()
            } catch {
                alertToast.toast = AlertToast(displayMode: .hud, type: .error(.red), title: "同步小组件失败", subTitle: error.localizedDescription)
                print(error)
            }
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    func checkVersion() async {
        // Checked before the request so that turning the switch off sends nothing.
        guard user.shouldAutoCheckAppUpdate,
              let installedBuild = CFQServer.Stats.installedIOSBuild,
              let latestBuild = await CFQServer.Stats.latestIOSBuild(),
              !Task.isCancelled,
              SettingsLogic.shouldPromptAppUpdate(
                  autoCheck: user.shouldAutoCheckAppUpdate, installed: installedBuild,
                  latest: latestBuild, dismissed: dismissed) else { return }
        let updateAlert = Alert(
            title: Text("发现新版本"),
            message: Text("当前版本为：Build \(installedBuild)\n最新版本为：Build \(latestBuild)\n是否前往更新？"),
            primaryButton: .default(Text("前往Testflight")) {
                UIApplication.shared.open(URL(string: "itms-beta://testflight.apple.com/join/OBC08JvQ")!)
            },
            secondaryButton: .cancel(Text("取消")))
        dismissed = true
        alertToast.alert = updateAlert
    }

    /// Days since the most recent play across the games that actually have records.
    static func daysSinceLastPlayed(maiLatest: Int?, chuLatest: Int?, now: Int) -> Int? {
        let days = [maiLatest, chuLatest].compactMap { $0 }.map { (now - $0) / 86400 }
        return days.min()
    }

    func loadDays() {
        let maiLatest = user.maimai.recent.map { $0.timestamp }.max()
        let chuLatest = user.chunithm.recent.map { $0.timestamp }.max()
        attendanceReminder = HomeAttendanceReminderLogic.resolve(
            maiLatest: maiLatest,
            chuLatest: chuLatest
        )
    }
}

#Preview {
    NavigationStack {
        HomeView(user: CFQNUser())
    }
}

/// Centered refresh toolbar glyph immune to UIBarButtonItem rotation-anchor drift.
private struct HomeRefreshToolbarIcon: View {
    let isRefreshing: Bool
    let reduceMotion: Bool

    var body: some View {
        if #available(iOS 18.0, *) {
            Image(systemName: "arrow.clockwise")
                .font(.body.weight(.medium))
                .frame(width: 22, height: 22)
                .symbolEffect(
                    .rotate.byLayer,
                    options: .repeating,
                    isActive: isRefreshing && !reduceMotion
                )
        } else {
            TimelineView(.animation(paused: !isRefreshing || reduceMotion)) { context in
                let angle: Double = (isRefreshing && !reduceMotion)
                    ? context.date.timeIntervalSinceReferenceDate
                        .truncatingRemainder(dividingBy: 1.0) * 360.0
                    : 0
                Image(systemName: "arrow.clockwise")
                    .font(.body.weight(.medium))
                    .frame(width: 22, height: 22)
                    .compositingGroup()
                    .rotationEffect(.degrees(angle), anchor: .center)
            }
        }
    }
}
