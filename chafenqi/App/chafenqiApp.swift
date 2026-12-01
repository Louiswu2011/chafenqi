//
//  chafenqiApp.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/1/6.
//

import SwiftUI
import NetworkExtension
import WidgetKit

var credits = """
特别感谢：
@SoreHait
@Diving-Fish - 舞萌DX/中二节奏查分器
@bakapiano - 查分器更新方案
sdvx.in - 谱面预览
And You
"""

private let quickActionService = QuickActionService.shared
let sharedContainer = UserDefaults(suiteName: "group.com.nltv.chafenqi.shared")!

@main
struct chafenqiApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    // @StateObject var user = CFQUser.loadFromCache()
    @StateObject var newUser = CFQNUser()
    
    @State var currentTab: RootTab = .home
    @State var refreshToken = 0
    
    @ObservedObject var service = TunnelManagerService.shared
    
    @Environment(\.scenePhase) var scenePhase
    
    let cacheController = CacheController.shared
    
    var body: some Scene {
        WindowGroup {
            rootContent
                .environment(\.managedObjectContext, cacheController.container.viewContext)
                .onOpenURL { url in
                    if url.action == .refresh {
                        currentTab = .home
                        refreshToken += 1
                    } else if let identifier = url.tabIdentifier {
                        currentTab = identifier.rootTab
                    }
                }
                .onContinueUserActivity("StartProxyIntent", perform: { activity in
                    print("Starting proxy in main app")
                    withProxyManager { manager in
                        manager.loadFromPreferences { _ in
                            manager.isEnabled = true
                            manager.saveToPreferences { _ in
                                do {
                                    try manager.connection.startVPNTunnel()
                                } catch {
                                    print("Failed to start proxy.")
                                    print(error)
                                }
                            }
                        }
                    }
                })
                .onContinueUserActivity("StopProxyIntent", perform: { activity in
                    print("Stopping proxy in main app")
                    withProxyManager { manager in
                        manager.connection.stopVPNTunnel()
                    }
                    // Prepare for refresh action
                    currentTab = .home
                })
                .onChange(of: scenePhase, perform: { newValue in
                    switch newValue {
                    case .active:
                        performActionIfNeeded()
                    case .background:
                        WidgetCenter.shared.reloadAllTimelines()
                    default:
                        break
                    }
                })
        }
    }
    
    @ViewBuilder
    private var rootContent: some View {
        #if DEBUG
        if let params = Self.chartPreviewBenchParams() {
            NavigationView { MaimaiChartPreviewView(params: params) }
                .navigationViewStyle(.stack)
        } else {
            RootView(user: newUser, currentTab: $currentTab, refreshToken: refreshToken)
        }
        #else
        RootView(user: newUser, currentTab: $currentTab, refreshToken: refreshToken)
        #endif
    }

    #if DEBUG
    /// 启动参数 `-chartPreviewBench [-chartPreviewScale n]`：直接进入谱面预览自动测速，不经过登录。
    static func chartPreviewBenchParams(arguments: [String] = ProcessInfo.processInfo.arguments) -> MaimaiChartPreviewParams? {
        guard arguments.contains("-chartPreviewBench") else { return nil }
        var scale: Double? = nil
        if let i = arguments.firstIndex(of: "-chartPreviewScale"), i + 1 < arguments.count {
            scale = Double(arguments[i + 1])
        }
        return MaimaiChartPreviewParams(musicId: 900002, type: "DX", levelIndex: 3, debug: true, bench: true, scale: scale)
    }
    #endif

    func withProxyManager(_ body: @escaping (NETunnelProviderManager) -> Void) {
        service.loadProfile { result in
            switch result {
            case .success:
                guard let manager = service.manager else {
                    print("Proxy manager is missing after loading profile.")
                    return
                }
                DispatchQueue.main.async {
                    body(manager)
                }
            case .failure(let error):
                print("Failed to load proxy profile: \(error)")
            }
        }
    }
    
    func performActionIfNeeded() {
      guard let action = quickActionService.action else { return }

      switch action {
      case .oneClickUpload:
          let shortcutName = "一键传分".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)!
          let callbackUrl = "chafenqi://refresh".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)!
          UIApplication.shared.open(URL(string: "shortcuts://x-callback-url/run-shortcut?name=\(shortcutName)&x-success=\(callbackUrl)")!)
      }

      quickActionService.action = nil
    }

}

enum TabIdentifier: Hashable {
    case home, recent, list, tool, upload
}

enum RootTab: Hashable {
    case home, updater, songs
}

extension TabIdentifier {
    var rootTab: RootTab {
        switch self {
        case .home, .recent: return .home
        case .upload, .tool: return .updater
        case .list: return .songs
        }
    }
}

enum UrlAction: Hashable {
    case refresh
}

extension URL {
    var isDeeplink: Bool {
        return scheme == "chafenqi"
    }
    
    var action: UrlAction? {
        guard isDeeplink else { return nil }
        
        switch host {
        case "refresh": return .refresh
        default: return nil
        }
    }
    
    var tabIdentifier: TabIdentifier? {
        guard isDeeplink else { return nil }
        
        switch host {
        case "home": return .home
        case "recent": return .recent
        case "list": return .list
        case "tool": return .tool
        case "upload": return .upload
        default: return nil
        }
    }
}

public func print(_ items: Any..., separator: String = " ", terminator: String = "\n") {
    let output = items.map { "\($0)" }.joined(separator: separator)
    Swift.print(output, terminator: terminator)
    Logger.shared.append(output)
}
