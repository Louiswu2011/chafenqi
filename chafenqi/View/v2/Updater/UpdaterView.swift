//
//  UpdaterView.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/5/8.
//

import SwiftUI
import AlertToast
import CoreImage.CIFilterBuiltins
import FirebaseAnalytics
import NetworkExtension
import Combine

struct UpdaterView: View {
    private enum UpdaterAlertKind: Identifiable {
        case uninstallProfile
        case shortcutGuide

        var id: Self { self }
    }

    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ObservedObject var user: CFQNUser
    @ObservedObject var service = TunnelManagerService.shared
    @ObservedObject var alertToast = AlertToastModel.shared

    @State private var isShowingHelp = false
    @State private var qrSheetGame: UpdaterGameKind?
    @State private var isShowingBind = false
    @State private var isLoadingForwardFish = false
    @State private var isNoticeExpanded = false

    @State private var activeAlert: UpdaterAlertKind?
    @State private var fishTokenStatus: FishTokenStatus = .valid
    @State private var fishSyncMessage: UpdaterFishSyncOutcome?

    @State private var lastProxyStatus: NEVPNStatus? = nil
    @State private var chuniHealth: UpdaterServerHealth = .loading
    @State private var maiHealth: UpdaterServerHealth = .loading
    @State private var uploadProgress: UpdaterUploadProgressState = .idle

    @State private var copiedGame: UpdaterGameKind? = nil
    @State private var copyResetTask: Task<Void, Never>? = nil
    @State private var isPulsing = false

    @State private var isSubmittingProxy = false
    @State private var proxyError: String?
    @State private var proxyNotice: String?
    @State private var lastIntentStart = true
    @State private var awaitingUserConnect = false
    @State private var submitTimeoutTask: Task<Void, Never>? = nil

    @State private var isScreenVisible = false
    @State private var statusCheckTimer = Timer.publish(every: 3, tolerance: 0.5, on: .main, in: .common).autoconnect()

    @State private var cookieStatuses = UpdaterCookieStatuses.initial

    private var proxyDisplayState: UpdaterProxyDisplayState {
        UpdaterProxyDisplayState(status: lastProxyStatus)
    }

    private var isProxySwitchOn: Bool {
        proxyDisplayState.isDisplayedOn
    }

    private var activeUserTheme: SongGameTheme {
        UpdaterGameKind(mode: user.currentMode).theme
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                heroStatusCard
                gameActionSection
                troubleshootingBanner
                settingsAndMaintenanceSection
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 28)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .refreshable {
            await loadVar()
        }
        .onAppear {
            isScreenVisible = true
            refreshStatus()
            statusCheckTimer = Timer.publish(every: 3, tolerance: 0.5, on: .main, in: .common).autoconnect()
            updatePulseAnimation()
        }
        .onDisappear {
            isScreenVisible = false
            statusCheckTimer.upstream.connect().cancel()
            copyResetTask?.cancel()
            copiedGame = nil
            awaitingUserConnect = false
            submitTimeoutTask?.cancel()
            isSubmittingProxy = false
            isPulsing = false
        }
        .task {
            await loadVar()
        }
        .task {
            await checkFishToken()
        }
        .onReceive(statusCheckTimer) { _ in
            guard isScreenVisible else { return }
            Task {
                try? await updateUploadStatus()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NEVPNStatusDidChange).receive(on: DispatchQueue.main)) { _ in
            refreshStatus()
        }
        .onReceive(NotificationCenter.default.publisher(for: .NEVPNConfigurationChange).receive(on: DispatchQueue.main)) { _ in
            refreshStatus()
        }
        .onChange(of: proxyDisplayState) { _, _ in
            updatePulseAnimation()
        }
        .onChange(of: uploadProgress.isAnyUploading) { _, _ in
            updatePulseAnimation()
        }
        .sheet(item: $qrSheetGame) { game in
            UpdaterQRCodeView(maiStr: makeUrl(mode: 1), chuStr: makeUrl(mode: 0), initialGame: game)
        }
        .sheet(isPresented: $isShowingBind) {
            NavigationStack {
                TokenUploderView(user: user)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("关闭") {
                                isShowingBind = false
                            }
                        }
                    }
            }
        }
        .sheet(isPresented: $isShowingHelp) {
            UpdaterHelpView(isShowingHelp: $isShowingHelp, theme: activeUserTheme)
        }
        .alert(
            alertTitle(for: activeAlert),
            isPresented: Binding(
                get: { activeAlert != nil },
                set: { isPresented in
                    if !isPresented {
                        activeAlert = nil
                    }
                }
            ),
            presenting: activeAlert
        ) { kind in
            alertActions(for: kind)
        } message: { kind in
            Text(alertMessage(for: kind))
        }
        .toast(isPresenting: $alertToast.show) {
            alertToast.toast
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Analytics.logEvent("updater_help_clicked", parameters: nil)
                    isShowingHelp = true
                } label: {
                    Image(systemName: "questionmark.circle")
                }
                .accessibilityLabel("传分帮助")
                #if DEBUG
                .accessibilityIdentifier("updater.help")
                #endif
            }
        }
        .analyticsScreen(name: "updater_screen")
    }

    // MARK: - Section 1: Hero Card

    private var heroGlowColor: Color {
        if uploadProgress.isAnyUploading {
            let theme = uploadProgress.activeTheme ?? activeUserTheme
            return theme.primaryColor(for: colorScheme)
                .opacity(colorScheme == .dark ? 0.16 : 0.12)
        }
        switch proxyDisplayState.tone {
        case .connected:
            return UpdaterSemanticPalette.greenInk(for: colorScheme)
                .opacity(colorScheme == .dark ? 0.16 : 0.12)
        case .accent:
            return activeUserTheme.primaryColor(for: colorScheme)
                .opacity(colorScheme == .dark ? 0.14 : 0.10)
        case .neutral:
            return .clear
        }
    }

    private var heroIconForeground: Color {
        if uploadProgress.isAnyUploading || proxyDisplayState.tone == .accent {
            let theme = uploadProgress.activeTheme ?? activeUserTheme
            return theme.primaryColor(for: colorScheme)
        }
        switch proxyDisplayState.tone {
        case .connected:
            return UpdaterSemanticPalette.greenInk(for: colorScheme)
        case .accent:
            return activeUserTheme.primaryColor(for: colorScheme)
        case .neutral:
            return .secondary
        }
    }

    private var heroIconBackground: Color {
        if uploadProgress.isAnyUploading || proxyDisplayState.tone == .accent {
            let theme = uploadProgress.activeTheme ?? activeUserTheme
            return theme.softTintColor(for: colorScheme)
        }
        switch proxyDisplayState.tone {
        case .connected:
            return UpdaterSemanticPalette.greenSoftBackground(for: colorScheme)
        case .accent:
            return activeUserTheme.softTintColor(for: colorScheme)
        case .neutral:
            return Color(.tertiarySystemFill)
        }
    }

    private var heroIconName: String {
        if uploadProgress.isAnyUploading || proxyDisplayState == .connected {
            return "shield.fill"
        }
        return "shield.lefthalf.filled"
    }

    private var heroDotColor: Color {
        if uploadProgress.isAnyUploading || proxyDisplayState == .connected {
            return UpdaterSemanticPalette.greenInk(for: colorScheme)
        }
        if proxyDisplayState == .connecting {
            return UpdaterSemanticPalette.amberInk(for: colorScheme)
        }
        return Color(.tertiaryLabel)
    }

    private var shouldPulseDot: Bool {
        !reduceMotion && (proxyDisplayState == .connecting || uploadProgress.isAnyUploading)
    }

    private var heroStatusCard: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(heroIconBackground)
                    .frame(width: 44, height: 44)
                    .overlay {
                        Image(systemName: heroIconName)
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundStyle(heroIconForeground)
                    }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 7) {
                        Text("代理")
                            .font(.headline)
                            .foregroundStyle(.primary)

                        Circle()
                            .fill(heroDotColor)
                            .frame(width: 7, height: 7)
                            .scaleEffect(shouldPulseDot && isPulsing ? 1.35 : 1.0)
                            .opacity(shouldPulseDot && isPulsing ? 0.55 : 1.0)
                    }

                    Text(proxyDisplayState.statusText)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 8)

                Toggle("代理", isOn: proxyToggleBinding)
                    .labelsHidden()
                    .tint(Color.green)
                    .disabled(isSubmittingProxy)
                    .sensoryFeedback(.impact(weight: .light), trigger: isProxySwitchOn)
                    #if DEBUG
                    .accessibilityIdentifier("updater.proxy")
                    #endif
            }

            proxyFeedbackRow

            Divider()
                .padding(.vertical, 13)

            uploadProgressSection
        }
        .padding(16)
        .background(alignment: .top) {
            LinearGradient(
                colors: [heroGlowColor, .clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 86)
        }
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    @ViewBuilder
    private var proxyFeedbackRow: some View {
        if let message = proxyError ?? proxyNotice {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(UpdaterSemanticPalette.redInk(for: colorScheme))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if proxyError != nil {
                    Button("重试") {
                        retryProxyAction()
                    }
                    .font(.footnote.weight(.semibold))
                    .disabled(isSubmittingProxy)
                }
            }
            .padding(.top, 10)
        }
    }

    @ViewBuilder
    private var uploadProgressSection: some View {
        if uploadProgress.isIdle {
            HStack(spacing: 10) {
                Text("上传状态")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("未开始上传")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        } else {
            VStack(spacing: 11) {
                ForEach(uploadProgress.visibleTracks) { track in
                    uploadTrackRow(track: track, isDual: uploadProgress.isDualActive)
                }
            }
        }
    }

    private func uploadTrackRow(track: UpdaterUploadTrack, isDual: Bool) -> some View {
        let gameColor = track.game.theme.primaryColor(for: colorScheme)
        let greenColor = UpdaterSemanticPalette.greenInk(for: colorScheme)

        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(track.game.displayName)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(isDual ? gameColor : .primary)

                Spacer(minLength: 8)

                if track.isCompleted {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption.weight(.semibold))
                        Text(track.stageTitle)
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(greenColor)
                } else {
                    HStack(spacing: 6) {
                        Text(track.stageTitle)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.primary)
                        if let stepCounter = track.stepCounterText {
                            Text(stepCounter)
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            GeometryReader { proxy in
                let fraction = min(max(track.fractionCompleted, 0), 1)
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color(.tertiarySystemFill))
                        .frame(height: 5)

                    Capsule()
                        .fill(track.isCompleted ? greenColor : gameColor)
                        .frame(width: max(proxy.size.width * fraction, 5), height: 5)
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.35), value: fraction)
                }
            }
            .frame(height: 5)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(track.accessibilitySummary)
    }

    // MARK: - Section 2: Collapsible Troubleshooting Banner

    private var troubleshootingBanner: some View {
        Button {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) {
                isNoticeExpanded.toggle()
            }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "questionmark.circle")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)

                    Text(UpdaterCopy.linkOpenFailureTitle)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.primary)

                    Spacer()

                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(isNoticeExpanded ? 180 : 0))
                }

                if isNoticeExpanded {
                    Text(UpdaterCopy.linkOpenFailureTip)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(isNoticeExpanded ? "已展开" : "已收起")
        .accessibilityHint("双击展开或收起")
    }

    // MARK: - Section 3: Dual Game Action Cards

    private var gameActionSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            if dynamicTypeSize > .xLarge {
                VStack(spacing: 12) {
                    gameActionCard(for: .maimai, health: maiHealth)
                    gameActionCard(for: .chunithm, health: chuniHealth)
                }
            } else {
                HStack(alignment: .top, spacing: 11) {
                    gameActionCard(for: .maimai, health: maiHealth)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    gameActionCard(for: .chunithm, health: chuniHealth)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }
                .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 6) {
                Image(systemName: "lock.shield")
                    .font(.caption)
                Text("上传链接与二维码包含账号凭证，请勿分享给他人")
                    .font(.caption)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
        }
    }

    private func gameActionCard(for game: UpdaterGameKind, health: UpdaterServerHealth) -> some View {
        let isCopied = copiedGame == game
        let theme = game.theme
        let primaryBg = isCopied
            ? UpdaterSemanticPalette.copySuccessFill(for: colorScheme)
            : theme.primaryColor(for: colorScheme)
        let primaryFg = isCopied
            ? UpdaterSemanticPalette.copySuccessForeground(for: colorScheme)
            : theme.primaryButtonForegroundColor(for: colorScheme)

        return VStack(alignment: .leading, spacing: 11) {
            VStack(alignment: .leading, spacing: 5) {
                Text(game.displayName)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                serverHealthLabel(health)
            }

            Spacer(minLength: 0)

            VStack(spacing: 8) {
                Button {
                    copyUrlToClipboard(mode: game.qrCodeMode)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                            .font(.subheadline.weight(.semibold))
                        Text(isCopied ? "已复制" : "复制链接")
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .foregroundStyle(primaryFg)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 42)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(primaryBg)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!user.didLogin)
                .opacity(user.didLogin ? 1 : 0.45)
                .sensoryFeedback(.success, trigger: copiedGame) { _, new in new == game }
                .accessibilityLabel("复制\(game.displayName)传分链接")
                .accessibilityValue(isCopied ? "已复制" : "")

                Button {
                    qrSheetGame = game
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "qrcode")
                            .font(.subheadline.weight(.semibold))
                        Text("二维码")
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .foregroundStyle(theme.primaryColor(for: colorScheme))
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 38)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color(.tertiarySystemFill))
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("显示\(game.displayName)传分二维码")
                #if DEBUG
                .accessibilityIdentifier(game == .maimai ? "updater.qrCode" : "updater.qrCode.chunithm")
                #endif
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    @ViewBuilder
    private func serverHealthLabel(_ health: UpdaterServerHealth) -> some View {
        Group {
            switch health {
            case .loading:
                HStack(spacing: 5) {
                    ProgressView()
                        .controlSize(.mini)
                    Text(health.statusText)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            case .unavailable:
                Text(health.statusText)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            case .smooth, .slow, .congested, .severe:
                HStack(spacing: 4) {
                    Text(health.statusText)
                        .foregroundStyle(UpdaterSemanticPalette.healthColor(health.tone, for: colorScheme))
                    if let duration = health.formattedDuration {
                        Text("· \(duration)")
                            .foregroundStyle(.secondary)
                    }
                }
                .font(.caption.weight(.semibold).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            }
        }
        .frame(minHeight: 16, alignment: .leading)
    }

    // MARK: - Section 4: Settings & Maintenance

    private var settingsAndMaintenanceSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                sectionHeader("传分设置")

                VStack(spacing: 0) {
                    fishSettingRow
                    Divider().padding(.leading, 15)
                    toggleSettingRow(
                        title: "自动跳转到微信",
                        subtitle: "代理连接成功后自动打开扫一扫",
                        isOn: $user.proxyAutoJump
                    )
                    Divider().padding(.leading, 15)
                    toggleSettingRow(
                        title: "使用备用传分链接",
                        subtitle: "主传分地址无法访问时启用",
                        isOn: $user.useAlternativeUploadUrl
                    )
                }
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                )
            }

            VStack(alignment: .leading, spacing: 8) {
                sectionHeader("快捷方式与维护")

                VStack(spacing: 0) {
                    Button {
                        activeAlert = .shortcutGuide
                    } label: {
                        HStack(spacing: 12) {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(activeUserTheme.softTintColor(for: colorScheme))
                                .frame(width: 28, height: 28)
                                .overlay {
                                    Image(systemName: "square.stack.3d.up.fill")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(activeUserTheme.primaryColor(for: colorScheme))
                                }

                            Text("添加到快捷指令")
                                .font(.body)
                                .foregroundStyle(.primary)

                            Spacer(minLength: 8)

                            HStack(spacing: 5) {
                                Text("一键传分")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Color(.tertiaryLabel))
                            }
                        }
                        .padding(.horizontal, 15)
                        .padding(.vertical, 12)
                        .frame(minHeight: 48)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Divider().padding(.leading, 15)

                    Button {
                        activeAlert = .uninstallProfile
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("卸载描述文件…")
                                .font(.body)
                                .foregroundStyle(UpdaterSemanticPalette.redInk(for: colorScheme))
                            Text("仅在代理异常时重新安装")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 15)
                        .padding(.vertical, 11)
                        .frame(minHeight: 48)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                )
            }
        }
    }

    private func fishBindButton(subtitle: String, action: String) -> some View {
        Button {
            isShowingBind = true
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("上传到水鱼网")
                        .font(.body)
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 8)

                HStack(spacing: 5) {
                    Text(action)
                        .font(.subheadline.weight(.semibold))
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                }
                .foregroundStyle(SongGameTheme.maimai.primaryColor(for: colorScheme))
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 11)
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var fishSettingRow: some View {
        if user.remoteOptions.fishToken.isEmpty {
            fishBindButton(subtitle: "尚未绑定水鱼账号", action: "去绑定")
        } else if fishTokenStatus == .expired {
            fishBindButton(subtitle: "水鱼 Token 已失效", action: "更新")
        } else {
            Toggle(isOn: forwardToFishBinding) {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("上传到水鱼网")
                            .font(.body)
                            .foregroundStyle(.primary)
                        if isLoadingForwardFish {
                            Text("正在同步设置…")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else if let message = fishSyncMessage?.rowMessage {
                            HStack(spacing: 6) {
                                Text(message)
                                    .font(.caption)
                                    .foregroundStyle(UpdaterSemanticPalette.amberInk(for: colorScheme))
                                if fishSyncMessage == .unconfirmed {
                                    Button("重新同步") { resyncForwardFish() }
                                        .font(.caption.weight(.semibold))
                                        .buttonStyle(.borderless)
                                }
                            }
                        } else {
                            Text("传分时自动同步至 Diving-Fish")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if isLoadingForwardFish {
                        ProgressView()
                            .controlSize(.small)
                    }
                }
            }
            .disabled(isLoadingForwardFish)
            .padding(.horizontal, 15)
            .padding(.vertical, 11)
            .frame(minHeight: 48)
        }
    }

    private func toggleSettingRow(title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body)
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 11)
        .frame(minHeight: 48)
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
    }

    // MARK: - Alerts

    private func alertTitle(for kind: UpdaterAlertKind?) -> String {
        switch kind {
        case .uninstallProfile: return "警告"
        case .shortcutGuide, .none: return "提示"
        }
    }

    private func alertMessage(for kind: UpdaterAlertKind) -> String {
        switch kind {
        case .uninstallProfile:
            return "仅当代理出现问题时才需要重新安装描述文件"
        case .shortcutGuide:
            return "请前往QQ群文件下载\"oneclick.shortcut\"并导入到快捷指令中使用。"
        }
    }

    @ViewBuilder
    private func alertActions(for kind: UpdaterAlertKind) -> some View {
        switch kind {
        case .uninstallProfile:
            Button("取消", role: .cancel) {}
            Button("卸载", role: .destructive) {
                removeProxyProfile()
            }
        case .shortcutGuide:
            Button("好", role: .cancel) {}
        }
    }

    private func updatePulseAnimation() {
        if shouldPulseDot {
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                isPulsing = true
            }
        } else {
            withAnimation(.default) {
                isPulsing = false
            }
        }
    }

    // MARK: - Business Logic & Networking

    private var forwardToFishBinding: Binding<Bool> {
        Binding(
            get: { user.remoteOptions.forwardToFish },
            set: { newValue in
                guard !isLoadingForwardFish else { return }
                let previous = user.remoteOptions.forwardToFish
                user.remoteOptions.forwardToFish = newValue
                isLoadingForwardFish = true
                fishSyncMessage = nil
                Task {
                    let outcome = await uploadForwardFish(newValue: newValue)
                    await MainActor.run {
                        if outcome == .writeFailed {
                            user.remoteOptions.forwardToFish = previous
                        }
                        fishSyncMessage = outcome == .confirmed ? nil : outcome
                        isLoadingForwardFish = false
                    }
                }
            }
        )
    }

    /// Re-reads the server value after an unconfirmed write.
    private func resyncForwardFish() {
        guard !isLoadingForwardFish else { return }
        isLoadingForwardFish = true
        Task {
            let value = await CFQUserServer.fetchUserOption(authToken: user.jwtToken, param: "forwarding_fish")
            await MainActor.run {
                if value == "true" || value == "false" {
                    user.remoteOptions.forwardToFish = value == "true"
                    fishSyncMessage = nil
                } else {
                    fishSyncMessage = .unconfirmed
                }
                isLoadingForwardFish = false
            }
        }
    }

    func loadVar() async {
        do {
            try await makeServerStatusText()
        } catch {
            if !Task.isCancelled {
                chuniHealth = .unavailable
                maiHealth = .unavailable
            }
        }

        do {
            try await updateUploadStatus()
        } catch {
            print(error)
        }

        await updateCookieStatus()
    }

    /// Background token check; never blocks the page and never shows an alert.
    func checkFishToken() async {
        guard user.proxyShouldPromptExpiring, !user.remoteOptions.fishToken.isEmpty else {
            fishTokenStatus = .valid
            return
        }
        let result = await user.testFishToken()
        if !Task.isCancelled {
            fishTokenStatus = result
        }
    }

    func loadForwardFish() {
        isLoadingForwardFish = true
        Task {
            user.remoteOptions.forwardToFish = await CFQUserServer.fetchUserOption(authToken: user.jwtToken, param: "forwarding_fish") == "true"
            isLoadingForwardFish = false
        }
    }

    func uploadForwardFish(newValue: Bool) async -> UpdaterFishSyncOutcome {
        let writeResult: Result<Bool, Error>
        do {
            writeResult = .success(try await CFQUserServer.uploadUserOption(authToken: user.jwtToken, param: "forwarding_fish", value: newValue ? "true" : "false"))
        } catch {
            writeResult = .failure(error)
        }
        guard case .success(true) = writeResult else {
            return .writeFailed
        }
        let confirmed = await CFQUserServer.fetchUserOption(authToken: user.jwtToken, param: "forwarding_fish")
        return UpdaterFishSyncOutcome.resolve(requested: newValue, writeResult: writeResult, confirmedValue: confirmed)
    }

    func updateCookieStatus() async {
        let token = user.jwtToken
        cookieStatuses = await UpdaterCookieStatuses.load(
            mai: { try await CFQUserServer.fetchCookieStatus(game: .Maimai, authToken: token) },
            chu: { try await CFQUserServer.fetchCookieStatus(game: .Chunithm, authToken: token) }
        )
    }

    func triggerQuickUpload(destination: CFQServer.GameType, authToken: String, forwarding: Bool) async {
        do {
            if !(try await CFQUserServer.fetchIsUploading(game: destination, authToken: authToken)) {
                try await CFQServer.triggerUpload(game: destination, authToken: authToken, forwarding: forwarding)
                alertToast.toast = AlertToast(displayMode: .hud, type: .complete(.green), title: "已开始上传", subTitle: "请留意App通知")
            } else {
                alertToast.toast = AlertToast(displayMode: .hud, type: .error(.yellow), title: "上传失败", subTitle: "您有正在进行的上传任务，请稍后")
            }
        } catch {
            print("[Updater] Perform quick upload failed", error)
            alertToast.toast = AlertToast(displayMode: .hud, type: .error(.red), title: "上传失败", subTitle: "无法启动快速上传服务")
        }
    }

    func updateUploadStatus() async throws {
        let status = try await CFQStatsServer.checkUploadStatus(authToken: user.jwtToken)
        await MainActor.run {
            let nextState = UpdaterUploadProgressState.transition(previous: uploadProgress, rawStatus: status)
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                uploadProgress = nextState
            }
        }
    }

    func makeServerStatusText() async throws {
        async let chuRaw = try? CFQStatsServer.getAvgUploadTime(for: 0)
        async let maiRaw = try? CFQStatsServer.getAvgUploadTime(for: 1)

        let (chuString, maiString) = await (chuRaw, maiRaw)
        chuniHealth = UpdaterServerHealth.from(rawString: chuString)
        maiHealth = UpdaterServerHealth.from(rawString: maiString)
    }

    var proxyToggleBinding: Binding<Bool> {
        Binding(
            get: {
                guard let status = lastProxyStatus else { return false }
                return Self.isProxyDisplayedOn(status)
            },
            set: { value in
                Analytics.logEvent("proxy_clicked", parameters: [
                    "game": value ? "start" : "stop" as NSObject])
                if value {
                    startProxyByUser()
                } else {
                    stopProxyByUser()
                }
            }
        )
    }

    static func isProxyDisplayedOn(_ status: NEVPNStatus) -> Bool {
        switch status {
        case .connected, .connecting, .reasserting:
            return true
        case .disconnected, .disconnecting, .invalid:
            return false
        @unknown default:
            return false
        }
    }

    static func shouldAutoJump(
        previous: NEVPNStatus?,
        current: NEVPNStatus,
        autoJump: Bool,
        awaitingUserConnect: Bool,
        isScreenVisible: Bool,
        isSceneActive: Bool
    ) -> Bool {
        autoJump
            && awaitingUserConnect
            && isScreenVisible
            && isSceneActive
            && current == .connected
            && previous != .connected
            && previous != .reasserting
    }

    private static let submitTimeout: Duration = .seconds(15)

    private func beginSubmit(starting: Bool) {
        lastIntentStart = starting
        isSubmittingProxy = true
        proxyError = nil
        proxyNotice = nil
        submitTimeoutTask?.cancel()
        submitTimeoutTask = Task {
            try? await Task.sleep(for: Self.submitTimeout)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard isSubmittingProxy else { return }
                isSubmittingProxy = false
                awaitingUserConnect = false
                if let status = service.manager?.connection.status,
                   !UpdaterProxyPhase.isSubmissionSettled(starting: lastIntentStart, status: status) {
                    proxyError = lastIntentStart ? "代理启动超时，请重试" : "代理关闭超时，请重试"
                }
            }
        }
    }

    private func finishSubmit(error: Error? = nil) {
        submitTimeoutTask?.cancel()
        isSubmittingProxy = false
        if let error {
            awaitingUserConnect = false
            proxyError = TunnelErrorText.message(for: error)
            print("[Updater] Proxy action failed:", error)
        }
    }

    private func retryProxyAction() {
        if lastIntentStart {
            startProxyByUser()
        } else {
            stopProxyByUser()
        }
    }

    func startProxyByUser() {
        guard !isSubmittingProxy, let manager = service.manager else { return }
        print("[Updater] Starting proxy...")
        beginSubmit(starting: true)
        awaitingUserConnect = true
        manager.loadFromPreferences { error in
            DispatchQueue.main.async {
                if let error {
                    finishSubmit(error: error)
                    return
                }
                manager.isEnabled = true
                manager.saveToPreferences { error in
                    DispatchQueue.main.async {
                        if let error {
                            finishSubmit(error: error)
                            return
                        }
                        do {
                            try manager.connection.startVPNTunnel()
                        } catch {
                            finishSubmit(error: error)
                        }
                    }
                }
            }
        }
    }

    func stopProxyByUser() {
        guard !isSubmittingProxy, let manager = service.manager else { return }
        print("[Updater] Stopping proxy...")
        if UpdaterProxyPhase.isSubmissionSettled(starting: false, status: manager.connection.status) {
            proxyError = nil
            return
        }
        beginSubmit(starting: false)
        awaitingUserConnect = false
        manager.connection.stopVPNTunnel()
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
            uploadProgress.reset()
        }
    }

    func refreshStatus() {
        let status = service.manager?.connection.status
        let previous = lastProxyStatus
        self.lastProxyStatus = status

        if let status,
           let previous,
           Self.isProxyDisplayedOn(previous),
           !Self.isProxyDisplayedOn(status) {
            awaitingUserConnect = false
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                uploadProgress.reset()
            }
        }

        if let status, isSubmittingProxy,
           UpdaterProxyPhase.isSubmissionSettled(starting: lastIntentStart, status: status) {
            finishSubmit()
        }

        if let status, Self.shouldAutoJump(
            previous: previous,
            current: status,
            autoJump: user.proxyAutoJump,
            awaitingUserConnect: awaitingUserConnect,
            isScreenVisible: isScreenVisible,
            isSceneActive: scenePhase == .active
        ) {
            awaitingUserConnect = false
            if let url = URL(string: "weixin://scanqrcode") {
                openURL(url) { accepted in
                    if !accepted {
                        proxyNotice = UpdaterCopy.wechatOpenFailed
                    }
                }
            }
        }
    }

    func removeProxyProfile() {
        service.removeProfile { result in
            uploadProgress.reset()
            awaitingUserConnect = false
            if case .failure(let error) = result {
                proxyNotice = "卸载描述文件失败：" + TunnelErrorText.message(for: error)
            }
        }
    }

    func copyUrlToClipboard(mode: Int) {
        let pasteboard = UIPasteboard.general
        pasteboard.string = makeUrl(mode: mode)

        let game = UpdaterGameKind(mode: mode)
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) {
            copiedGame = game
        }
        copyResetTask?.cancel()
        copyResetTask = Task {
            try? await Task.sleep(for: .seconds(1.6))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                    if copiedGame == game {
                        copiedGame = nil
                    }
                }
            }
        }

        print("[Updater] Url copied.")
    }

    func makeUrl(mode: Int) -> String {
        let destination = mode == 0 ? "chunithm" : "maimai"
        let address = user.useAlternativeUploadUrl ? SharedValues.alternativeUploadServerAddress : SharedValues.uploadServerAddress
        return "\(address)upload/\(destination)?jwt=\(user.jwtToken)"
    }
}

struct UpdaterView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationStack {
            UpdaterView(user: CFQNUser())
        }
    }
}

enum QRCodeGenerator {
    static let context = CIContext()
    static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 16
        return cache
    }()

    static func key(_ string: String, _ level: String) -> NSString { "\(level)|\(string)" as NSString }

    static func cached(_ string: String, level: String) -> UIImage? {
        cache.object(forKey: key(string, level))
    }
}

extension String {
    /// Returns a cached QR image, or nil for an empty string or when generation fails.
    func makeQRCode(correctionLevel: String = "M") -> UIImage? {
        guard !isEmpty else { return nil }
        let key = QRCodeGenerator.key(self, correctionLevel)
        if let hit = QRCodeGenerator.cache.object(forKey: key) { return hit }

        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(self.utf8)
        filter.correctionLevel = correctionLevel

        guard let outputImage = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 6, y: 6)),
              let cgimg = QRCodeGenerator.context.createCGImage(outputImage, from: outputImage.extent) else {
            return nil
        }
        let image = UIImage(cgImage: cgimg)
        QRCodeGenerator.cache.setObject(image, forKey: key)
        return image
    }
}
