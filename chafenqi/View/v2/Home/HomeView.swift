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
import SwiftUIBackports
import Inject

struct HomeView: View {
    private struct ActiveRefresh {
        let id: UUID
        let session: UUID
        let task: Task<Void, Never>
        let showsProgress: Bool
    }

    @Environment(\.managedObjectContext) var context
    @ObserveInjection var inject
    @ObservedObject var user: CFQNUser
    var refreshToken: Int = 0
    @ObservedObject var alertToast = AlertToastModel.shared
    
    @StateObject var team = CFQTeam()
    
    @AppStorage("settingsHomeArrangement") var homeArrangement = "最近动态|Rating分析|出勤记录|排行榜"
    @AppStorage("CFQUsername") var username = ""
    
    @State private var activeRefresh: ActiveRefresh?
    @State var dismissed = false
    @State var daysSinceLastPlayed = 0
    
    @State var firstLaunch = true
    
    var body: some View {
        VStack {
            if user.didLogin {
                ScrollView {
                    HomeNameplate(user: user)
                    if daysSinceLastPlayed > 0 && user.showDaysSinceLastPlayed {
                        Text("你已经有\(daysSinceLastPlayed)天没出勤了！")
                            .bold()
                    }
                    if !user.hideTeamEntry {
                        HomeTeam(team: team, user: user)
                    }
                    ForEach(HomeModuleRow.rows(from: homeArrangement)) { module in
                        switch module.name {
                        case "最近动态":
                            HomeRecent(user: user)
                        case "Rating分析":
                            HomeRating(user: user)
                        case "出勤记录":
                            HomeDelta(user: user)
                        case "排行榜":
                            HomeLeaderboard(user: user)
                        default:
                            Spacer()
                        }
                    }
                }
                .navigationTitle("主页")
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button {
                            withAnimation(.easeInOut(duration: 0.15)) {
                                user.currentMode.toggle()
                                team.refresh(user: user)
                            }
                        } label: {
                            Image(systemName: "arrow.left.arrow.right")
                        }
                        #if DEBUG
                        .accessibilityIdentifier("home.switchGame")
                        #endif
                    }
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button {
                            Task { await refresh() }
                        } label: {
                            if user.shouldShowRefreshButton {
                                Image(systemName: "arrow.counterclockwise")
                            }
                        }
                        .disabled(!user.shouldShowRefreshButton || activeRefresh != nil)
                        #if DEBUG
                        .accessibilityIdentifier("home.refresh")
                        #endif
                    }
                    ToolbarItem(placement: .navigationBarTrailing) {
                        NavigationLink {
                            Settings(user: user)
                        } label: {
                            Image(systemName: "gear")
                        }
                        #if DEBUG
                        .accessibilityIdentifier("home.settings")
                        #endif
                    }
                }
                .refreshable {
                    await refresh(showsProgress: false)
                }
                .overlay {
                    if activeRefresh?.showsProgress == true {
                        ProgressView(user.loadPrompt)
                            .padding(12)
                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                            .allowsHitTesting(false)
                    }
                }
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
        .onChange(of: refreshToken) { _ in
            Task { await refresh() }
        }
        .onChange(of: user.sessionID) { session in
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
        guard let installedBuild = CFQServer.Stats.installedIOSBuild,
              let latestBuild = await CFQServer.Stats.latestIOSBuild(),
              !Task.isCancelled, latestBuild > installedBuild, !dismissed else { return }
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
        daysSinceLastPlayed = Self.daysSinceLastPlayed(
            maiLatest: maiLatest, chuLatest: chuLatest, now: Int(Date().timeIntervalSince1970)) ?? 0
    }
}
