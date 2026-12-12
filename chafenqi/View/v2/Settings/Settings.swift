//
//  Settings.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/5/7.
//

import SwiftUI
import AlertToast

struct Settings: View {
    @AppStorage("shouldForceReload") private var shouldForceReload = false

    @ObservedObject private var alertToast = AlertToastModel.shared
    @ObservedObject var user: CFQNUser

    @State private var qqSummary = ""
    @State private var songListSubtitle = ""
    @State private var cacheSize = ""
    @State private var logCount = 0
    @State private var latestBuild: Int?
    @State private var widgetData = WidgetData.Customization()
    @State private var didLoadWidgetData = false

    @State private var showingLogoutAlert = false
    @State private var showingClearCacheAlert = false
    @State private var showingReloadAlert = false
    @State private var showingUpdateAlert = false
    @State private var showingMiniGame = false

    @FocusState private var focusedPriceField: PriceField?

    private let bundleVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
    private let bundleBuildNumber = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"

    private var newBuild: Int? {
        guard let latestBuild, let installed = CFQServer.Stats.installedIOSBuild, latestBuild > installed else { return nil }
        return latestBuild
    }

    var body: some View {
        List {
            SettingsAccountSection(
                user: user,
                username: user.username,
                isPremium: user.isPremium,
                premiumUntil: user.premiumUntil,
                qqSummary: qqSummary)
            SettingsHomeSection(
                user: user,
                widgetData: $widgetData,
                isPremium: user.isPremium,
                showDaysSinceLastPlayed: $user.showDaysSinceLastPlayed,
                showRefreshButton: $user.shouldShowRefreshButton,
                useVersionTheme: $user.homeUseCurrentVersionTheme,
                hideTeamEntry: $user.hideTeamEntry)
            SettingsUploadSection(
                user: user,
                hasFishToken: !user.remoteOptions.fishToken.isEmpty,
                promptLinking: $user.proxyShouldPromptLinking,
                promptExpiring: $user.proxyShouldPromptExpiring)
            SettingsAttendanceSection(
                maiPrice: $user.maiPricePerTrack,
                chuPrice: $user.chuPricePerTrack,
                focus: $focusedPriceField)
            SettingsAboutSection(
                autoCheck: $user.shouldAutoCheckAppUpdate,
                versionText: "\(bundleVersion) Build \(bundleBuildNumber)",
                newBuild: newBuild,
                onSecretTap: { showingMiniGame = true },
                onCheckVersion: { Task { await checkVersion() } })
            SettingsAdvancedSection(
                token: user.jwtToken,
                autoUpdate: $user.shouldAutoUpdateSongList,
                songListSubtitle: songListSubtitle,
                logCount: logCount,
                cacheSize: cacheSize,
                onCopyToken: copyToken,
                onClearCache: { showingClearCacheAlert = true },
                onReloadSongs: { showingReloadAlert = true })
            Section {
                Button(role: .destructive) {
                    showingLogoutAlert = true
                } label: {
                    Text("退出登录")
                        .frame(maxWidth: .infinity)
                }
                #if DEBUG
                .accessibilityIdentifier("settings.logout")
                #endif
            }
        }
        .settingsListStyle()
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("完成") { focusedPriceField = nil }
            }
        }
        .toast(isPresenting: $alertToast.show, duration: 1, tapToDismiss: true) {
            alertToast.toast
        }
        .alert("确定要退出登录吗？", isPresented: $showingLogoutAlert) {
            Button("取消", role: .cancel) {}
            Button("退出登录", role: .destructive) { user.logout() }
        }
        .alert("确定要清空吗？", isPresented: $showingClearCacheAlert) {
            Button("取消", role: .cancel) {}
            Button("清空", role: .destructive) {
                Task {
                    await CacheController.shared.clearCache()
                    cacheSize = await CacheController.shared.getCacheSize()
                }
            }
        } message: {
            Text("将清空所有图片缓存，该操作不可逆。")
        }
        .alert("确定要刷新吗？", isPresented: $showingReloadAlert) {
            Button("取消", role: .cancel) {}
            Button("刷新", role: .destructive) {
                shouldForceReload = true
                user.logout()
            }
        } message: {
            Text("将登出帐号，重新登录即可刷新歌曲列表。该操作耗时较长，请耐心等候。")
        }
        .alert("发现新版本", isPresented: $showingUpdateAlert) {
            Button("取消", role: .cancel) {}
            Button("前往Testflight") {
                if let url = URL(string: "itms-beta://testflight.apple.com/join/OBC08JvQ") {
                    UIApplication.shared.open(url)
                }
            }
        } message: {
            Text("当前版本为：Build \(bundleBuildNumber)\n最新版本为：Build \(latestBuild ?? 0)\n是否前往更新？")
        }
        .navigationDestination(isPresented: $showingMiniGame) {
            ClickGameView()
        }
        .onAppear {
            // Writing a @Published struct re-renders the whole stack even when the value is unchanged, so
            // only write when something actually has to change.
            if user.remoteOptions.fishToken.isEmpty && user.remoteOptions.forwardToFish {
                user.remoteOptions.forwardToFish = false
            }
            if !didLoadWidgetData {
                didLoadWidgetData = true
                if let decoded = try? JSONDecoder().decode(WidgetData.Customization.self, from: user.widgetCustom) {
                    widgetData = decoded
                }
            }
        }
        .task { await loadSummaries() }
        .task {
            guard user.shouldAutoCheckAppUpdate else { return }
            let build = await CFQServer.Stats.latestIOSBuild()
            if !Task.isCancelled, latestBuild != build { latestBuild = build }
        }
        .analyticsScreen(name: "settings_screen")
    }

    // MARK: Loading

    private func loadSummaries() async {
        let token = user.jwtToken
        let file = user.cacheDirectory.appendingPathComponent(CFQPersistentData.fileName)
        let defaults = user.cacheDefaults

        async let qq = CFQUserServer.getBindQQ(authToken: token)
        async let logs = Task.detached { Logger.shared.getAllLogs().count }.value
        async let size = CacheController.shared.getCacheSize()

        let (qqValue, count, sizeValue) = await (qq, logs, size)
        // One cheap stat call, so it stays on the main actor.
        let date = CFQPersistentData.songListUpdatedAt(defaults: defaults, file: file)
        guard !Task.isCancelled else { return }
        // Only write back values that changed: returning to this page must not re-layout the list.
        let qqText = qqValue.isEmpty ? "未绑定" : SettingsLogic.maskQQ(qqValue)
        let subtitle = SettingsLogic.songListSubtitle(updatedAt: date)
        if qqSummary != qqText { qqSummary = qqText }
        if songListSubtitle != subtitle { songListSubtitle = subtitle }
        if logCount != count { logCount = count }
        if cacheSize != sizeValue { cacheSize = sizeValue }
    }

    private func checkVersion() async {
        if latestBuild == nil {
            let build = await CFQServer.Stats.latestIOSBuild()
            guard !Task.isCancelled else { return }
            latestBuild = build
        }
        guard let installed = CFQServer.Stats.installedIOSBuild, let latest = latestBuild else {
            alertToast.toast = AlertToast(displayMode: .hud, type: .error(.red), title: "检查版本失败")
            return
        }
        if latest > installed {
            showingUpdateAlert = true
        } else {
            alertToast.toast = AlertToast(displayMode: .hud, type: .complete(.green), title: "已是最新版本")
        }
    }

    private func copyToken() {
        UIPasteboard.general.string = user.jwtToken
        alertToast.toast = AlertToast(displayMode: .hud, type: .complete(.green), title: "已复制")
    }
}

enum PriceField: Hashable {
    case maimai
    case chunithm
}

// MARK: - Account

private struct SettingsAccountSection: View {
    let user: CFQNUser
    let username: String
    let isPremium: Bool
    let premiumUntil: TimeInterval
    let qqSummary: String

    var body: some View {
        Section {
            SettingsAccountHeader(username: username, isPremium: isPremium, premiumUntil: premiumUntil)
            NavigationLink {
                UserLinkOptionView(user: user)
            } label: {
                SettingsRowLabel(
                    title: "账号关联", systemName: "link", color: SettingsBadgeColor.blue, trailing: qqSummary)
            }
            NavigationLink {
                RedeemView(user: user)
            } label: {
                SettingsRowLabel(
                    title: isPremium ? "续费会员" : "兑换会员", systemName: "crown.fill", color: SettingsBadgeColor.amber)
            }
        }
    }
}

private struct SettingsAccountHeader: View {
    let username: String
    let isPremium: Bool
    let premiumUntil: TimeInterval

    var body: some View {
        let subtitle = SettingsLogic.membershipSubtitle(isPremium: isPremium, premiumUntil: premiumUntil)
        HStack(spacing: 14) {
            Image("Icon")
                .resizable()
                .scaledToFill()
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color(.separator), lineWidth: 0.5))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(username)
                        .font(.title3.bold())
                        .lineLimit(1)
                    if isPremium { SettingsProCapsule() }
                }
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Home & appearance

private struct SettingsHomeSection: View {
    let user: CFQNUser
    @Binding var widgetData: WidgetData.Customization
    let isPremium: Bool
    @Binding var showDaysSinceLastPlayed: Bool
    @Binding var showRefreshButton: Bool
    @Binding var useVersionTheme: Bool
    @Binding var hideTeamEntry: Bool

    var body: some View {
        Section("主页与外观") {
            Toggle(isOn: $showDaysSinceLastPlayed) {
                SettingsRowLabel(
                    title: "显示距上次出勤天数", systemName: "calendar", color: SettingsBadgeColor.green)
            }
            Toggle(isOn: $showRefreshButton) {
                SettingsRowLabel(
                    title: "显示顶栏刷新按钮", subtitle: "关闭后仍可在主页下拉刷新",
                    systemName: "arrow.clockwise", color: SettingsBadgeColor.teal)
            }
            Toggle(isOn: $useVersionTheme) {
                SettingsRowLabel(
                    title: "使用版本主题色", systemName: "paintpalette.fill", color: SettingsBadgeColor.purple)
            }
            Toggle(isOn: $hideTeamEntry) {
                SettingsRowLabel(
                    title: "隐藏团队功能", systemName: "person.3.fill", color: SettingsBadgeColor.slate)
            }
            NavigationLink {
                SettingsHomeArrangement()
            } label: {
                SettingsRowLabel(
                    title: "主页模块排序", systemName: "line.3.horizontal", color: SettingsBadgeColor.indigo)
            }
            NavigationLink {
                if isPremium {
                    SettingsWidgetConfig(user: user, currentWidgetSettings: $widgetData)
                } else {
                    NotPremiumView(user: user)
                }
            } label: {
                HStack {
                    SettingsRowLabel(
                        title: "自定义桌面小组件", systemName: "square.grid.2x2.fill", color: SettingsBadgeColor.blue)
                    if !isPremium {
                        Spacer(minLength: 8)
                        SettingsProCapsule()
                    }
                }
            }
            NavigationLink {
                SettingsChartPreviewView()
            } label: {
                SettingsRowLabel(
                    title: "谱面预览", subtitle: "皮肤包、缓存与默认播放偏好",
                    systemName: "play.rectangle.fill", color: SettingsBadgeColor.purple)
            }
        }
    }
}

// MARK: - Upload

private struct SettingsUploadSection: View {
    let user: CFQNUser
    let hasFishToken: Bool
    @Binding var promptLinking: Bool
    @Binding var promptExpiring: Bool

    var body: some View {
        Section("传分与同步") {
            NavigationLink {
                TokenUploderView(user: user)
            } label: {
                HStack {
                    SettingsRowLabel(title: "水鱼网账号", systemName: "cloud.fill", color: SettingsBadgeColor.teal)
                    Spacer(minLength: 8)
                    SettingsStatusDot(
                        text: hasFishToken ? "已绑定" : "未绑定",
                        color: hasFishToken ? SettingsBadgeColor.green : Color(.systemGray3))
                }
            }
            Toggle(isOn: $promptLinking) {
                SettingsRowLabel(title: "提示未绑定水鱼账号", systemName: "bell.fill", color: SettingsBadgeColor.orange)
            }
            Toggle(isOn: $promptExpiring) {
                SettingsRowLabel(
                    title: "自动检查水鱼 Token", systemName: "checkmark.shield.fill", color: SettingsBadgeColor.green)
            }
        }
    }
}

// MARK: - Attendance

private struct SettingsAttendanceSection: View {
    @Binding var maiPrice: String
    @Binding var chuPrice: String
    var focus: FocusState<PriceField?>.Binding

    var body: some View {
        Section {
            SettingsPriceRow(
                title: "舞萌DX 单曲金额", color: SettingsBadgeColor.maimai, price: $maiPrice,
                focus: focus, field: .maimai)
            SettingsPriceRow(
                title: "中二节奏 单曲金额", color: SettingsBadgeColor.chunithm, price: $chuPrice,
                focus: focus, field: .chunithm)
        } header: {
            Text("出勤记录")
        }
    }
}

private struct SettingsPriceRow: View {
    let title: LocalizedStringKey
    let color: Color
    @Binding var price: String
    var focus: FocusState<PriceField?>.Binding
    let field: PriceField

    var body: some View {
        HStack {
            SettingsRowLabel(title: title, systemName: "yensign.circle.fill", color: color)
            Spacer(minLength: 8)
            HStack(spacing: 2) {
                Text("¥").foregroundStyle(.secondary)
                TextField("1.0", text: $price)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                    .focused(focus, equals: field)
                    .frame(width: 52)
                Text("/首").foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color(.tertiarySystemFill), in: Capsule())
        }
    }
}

// MARK: - About

private struct SettingsAboutSection: View {
    @Binding var autoCheck: Bool
    let versionText: String
    let newBuild: Int?
    let onSecretTap: () -> Void
    let onCheckVersion: () -> Void

    private static let groupURL = URL(string: "mqqapi://card/show_pslcard?src_type=internal&version=1&uin=706609485&authSig=MyMU8skdQzrZ0b7ClNlpboBonHCMzO4H3qROrB274Sel+Y89lxrBKGUoja2y/Ri7&card_type=group&source=external&jump_from=webapi")

    var body: some View {
        Section("关于") {
            NavigationLink {
                SponsorView()
            } label: {
                SettingsRowLabel(title: "鸣谢", systemName: "heart.fill", color: SettingsBadgeColor.pink)
            }
            SettingsRowLabel(
                title: "版本", systemName: "info.circle.fill", color: SettingsBadgeColor.slate, trailing: versionText)
                .contentShape(Rectangle())
                .onTapGesture(count: 5, perform: onSecretTap)
            Toggle(isOn: $autoCheck) {
                SettingsRowLabel(title: "自动检查新版本", systemName: "arrow.triangle.2.circlepath", color: SettingsBadgeColor.blue)
            }
            Button(action: onCheckVersion) {
                HStack {
                    SettingsRowLabel(title: "检查新版本", systemName: "sparkles", color: SettingsBadgeColor.blue)
                    if let newBuild {
                        Spacer(minLength: 8)
                        SettingsTextCapsule(text: "Build \(newBuild) 可用")
                    }
                }
                .contentShape(Rectangle())
            }
            .foregroundStyle(.primary)
            if let url = Self.groupURL {
                SettingsExternalLinkRow(
                    title: "加入QQ讨论群", systemName: "bubble.left.and.bubble.right.fill",
                    color: SettingsBadgeColor.indigo, destination: url)
            }
        }
    }
}

// MARK: - Advanced

private struct SettingsAdvancedSection: View {
    let token: String
    @Binding var autoUpdate: Bool
    let songListSubtitle: String
    let logCount: Int
    let cacheSize: String
    let onCopyToken: () -> Void
    let onClearCache: () -> Void
    let onReloadSongs: () -> Void

    var body: some View {
        Section("高级与数据") {
            SettingsTokenRow(token: token, onCopy: onCopyToken)
            Toggle(isOn: $autoUpdate) {
                SettingsRowLabel(
                    title: "自动更新歌曲列表", subtitle: songListSubtitle,
                    systemName: "music.note", color: SettingsBadgeColor.purple)
            }
            NavigationLink {
                LogView()
            } label: {
                SettingsRowLabel(
                    title: "调试输出", systemName: "terminal.fill", color: SettingsBadgeColor.slate,
                    trailing: logCount > 0 ? "\(logCount) 条" : nil)
            }
            Button(role: .destructive, action: onClearCache) {
                HStack {
                    SettingsRowLabel(title: "清空图片缓存", systemName: "trash.fill", color: SettingsBadgeColor.red)
                    Spacer(minLength: 8)
                    Text(cacheSize).foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            #if DEBUG
            .accessibilityIdentifier("settings.clearCache")
            #endif
            Button(role: .destructive, action: onReloadSongs) {
                SettingsRowLabel(
                    title: "刷新歌曲列表",
                    systemName: "arrow.clockwise", color: SettingsBadgeColor.red)
                    .contentShape(Rectangle())
            }
            #if DEBUG
            .accessibilityIdentifier("settings.reloadSongs")
            #endif
        }
    }
}

/// Two sibling `List` rows: the title row never moves, the full token row is inserted/removed by the list.
private struct SettingsTokenRow: View {
    let token: String
    let onCopy: () -> Void
    @State private var expanded = false
    @State private var copyCount = 0

    var body: some View {
        HStack {
            SettingsRowLabel(title: "查分器 Token", systemName: "key.fill", color: SettingsBadgeColor.slate)
            if !expanded {
                Spacer(minLength: 8)
                Text(SettingsLogic.maskToken(token))
                    .font(.footnote.monospaced())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { withAnimation(.snappy) { expanded.toggle() } }
        .onLongPressGesture(minimumDuration: 0.5) { copy() }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: "复制 Token") { copy() }
        .sensoryFeedback(.success, trigger: copyCount)

        if expanded {
            Text(token)
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onLongPressGesture(minimumDuration: 0.5) { copy() }
                .accessibilityAction(named: "复制 Token") { copy() }
        }
    }

    private func copy() {
        onCopy()
        copyCount += 1
    }
}

// MARK: - Shared with other pages

struct SettingsInfoLabelButton: View {
    let title: String
    let message: String
    
    let action: () -> Void
    let lineLimit: Int = 1
    
    var body: some View {
        HStack {
            Button {
                action()
            } label: {
                HStack {
                    Text(title)
                    Spacer()
                    Text(message)
                        .foregroundStyle(Color.gray)
                    Image(systemName: "chevron.right")
                        .foregroundStyle(Color.secondary)
                }
                .lineLimit(lineLimit)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
    }
}

struct Settings_Previews: PreviewProvider {
    static var previews: some View {
        NavigationStack { Settings(user: CFQNUser()) }
    }
}

struct ClientVersionData: Codable {
    var major: String = ""
    var minor: String = ""
    
    var majorBeta: String = ""
    var minorBeta: String = ""
    
    var currentLeadingBranch: String = ""
    
    static let empty = ClientVersionData()
    init() { self.major = "empty" }
    
    func hasNewVersion(major: String, minor: String) -> Bool {
        let localMinor = Int(minor) ?? 0
        let remoteMinor = Int(self.minor) ?? 0
        return localMinor < remoteMinor
    }
}
