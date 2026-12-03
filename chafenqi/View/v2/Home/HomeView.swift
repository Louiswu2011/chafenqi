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
    @Environment(\.managedObjectContext) var context
    @ObserveInjection var inject
    @ObservedObject var user: CFQNUser
    var refreshToken: Int = 0
    @ObservedObject var alertToast = AlertToastModel.shared
    
    @StateObject var team = CFQTeam()
    @State private var versionData = 0
    
    @AppStorage("settingsHomeArrangement") var homeArrangement = "最近动态|Rating分析|出勤记录|排行榜"
    @AppStorage("CFQUsername") var username = ""
    
    @State var refreshing = false
    @State var dismissed = false
    @State var daysSinceLastPlayed = 0
    
    @State var firstLaunch = true
    
    @State var bundleVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as! String
    @State var bundleBuildNumber = Bundle.main.infoDictionary?["CFBundleVersion"] as! String
    
    
    var body: some View {
        VStack {
            if refreshing {
                ProgressView(user.loadPrompt)
            } else if (user.didLogin) {
                ScrollView {
                    HomeNameplate(user: user)
                    if daysSinceLastPlayed > 0 && user.showDaysSinceLastPlayed {
                        Text("你已经有\(daysSinceLastPlayed)天没出勤了！")
                            .bold()
                    }
                    if !user.hideTeamEntry {
                        HomeTeam(team: team, user: user)
                    }
                    ForEach(homeArrangement.components(separatedBy: "|"), id: \.hashValue) { value in
                        switch value {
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
                            refresh()
                        } label: {
                            if user.shouldShowRefreshButton {
                                Image(systemName: "arrow.counterclockwise")
                            }
                        }
                        .disabled(!user.shouldShowRefreshButton)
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
                    refresh()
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
            refresh()
        }
        .toast(isPresenting: $alertToast.show, duration: 1, tapToDismiss: true) {
            alertToast.toast
        }
        .alert(isPresented: $alertToast.alertShow) {
            alertToast.alert
        }
        .enableInjection()
    }
    
    func refresh() {
        DispatchQueue.main.async {
            withAnimation(.easeInOut(duration: 0.15)) {
                refreshing = true
            }
        }
        Task {
            do {
                try await user.refresh()
                team.refresh(user: user)
                syncToWidget()
            } catch CFQNUserError.StaleRequest {
                print("[HomeView] Refresh superseded, ignoring.")
            } catch {
                print("[HomeView] Error refreshing record for", user.username, error)
                let errToast = AlertToast(displayMode: .hud, type: .error(.red), title: "加载出错", subTitle: error.localizedDescription)
                alertToast.toast = errToast
            }
            DispatchQueue.main.async {
                withAnimation(.easeInOut(duration: 0.15)) {
                    refreshing = false
                }
            }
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
        guard bundleBuildNumber != "83" else { return }
        do {
            let versionRequest = URLRequest(url: URL(string: "\(CFQServer.serverAddress)api/stat/version/app/ios")!)
            let (data, _) = try await URLSession.shared.data(for: versionRequest)
            versionData = Int(String(data: data, encoding: .utf8) ?? "83") ?? 83
            if versionData > Int(bundleBuildNumber) ?? 83 && !dismissed {
                let updateAlert = Alert(
                    title: Text("发现新版本"),
                    message: Text("当前版本为：Build \(bundleBuildNumber)\n最新版本为：Build \(versionData)\n是否前往更新？"),
                    primaryButton: .default(Text("前往Testflight")) {
                        UIApplication.shared.open(URL(string: "itms-beta://testflight.apple.com/join/OBC08JvQ")!)
                    },
                    secondaryButton: .cancel(Text("取消")))
                dismissed = true
                alertToast.alert = updateAlert
            }
        } catch {
            versionData = 83
        }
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
