//
//  UpdaterWelcomeView.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/2/8.
//

import SwiftUI

struct UpdaterWelcomeView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var user: CFQNUser
    @ObservedObject var service = TunnelManagerService.shared

    @State private var isInstalling = false
    @State private var installError: String?
    @State private var isShowingHelp = false

    private var theme: SongGameTheme {
        UpdaterGameKind(mode: user.currentMode).theme
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                headerSection
                privacyPointsCard
                actionButtons
            }
            .padding(.horizontal, 16)
            .padding(.top, 20)
            .padding(.bottom, 28)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .sheet(isPresented: $isShowingHelp) {
            UpdaterHelpView(isShowingHelp: $isShowingHelp, theme: theme)
        }
    }

    private var headerSection: some View {
        VStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(theme.softTintColor(for: colorScheme))
                .frame(width: 72, height: 72)
                .overlay {
                    Image(systemName: "checkmark.shield.fill")
                        .font(.system(size: 32, weight: .semibold))
                        .foregroundStyle(theme.primaryColor(for: colorScheme))
                }
                .padding(.bottom, 6)

            Text("安装本地传分描述文件")
                .font(.title2.bold())
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Text("首次使用传分功能需添加 iOS 本地网络扩展配置，用于在微信打开链接时安全捕获成绩数据。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 340)
        }
    }

    private var privacyPointsCard: some View {
        VStack(spacing: 0) {
            privacyPointRow(
                icon: "globe",
                title: "仅限华立查分域名",
                subtitle: "系统仅将 tgk-wcaime.wahlap.com 导向本地代理，不接管日常流量。"
            )

            Divider()
                .padding(.leading, 58)

            privacyPointRow(
                icon: "lock.fill",
                title: "本地可控，用完即关",
                subtitle: "传分完成后随时一键断开，不常驻后台，也不会读取微信聊天内容。"
            )

            Divider()
                .padding(.leading, 58)

            privacyPointRow(
                icon: "bolt.fill",
                title: "同时支持舞萌DX 与中二节奏",
                subtitle: "一次配置即可双游戏通用，并可按需自动同步水鱼网与快捷指令。"
            )
        }
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    private func privacyPointRow(icon: String, title: String, subtitle: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(theme.softTintColor(for: colorScheme))
                .frame(width: 32, height: 32)
                .overlay {
                    Image(systemName: icon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(theme.primaryColor(for: colorScheme))
                }
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
    }

    private var actionButtons: some View {
        VStack(spacing: 10) {
            Button {
                installProfileToDevice()
            } label: {
                HStack(spacing: 8) {
                    if isInstalling {
                        ProgressView()
                            .tint(theme.primaryButtonForegroundColor(for: colorScheme))
                    }
                    Text(isInstalling ? "正在调用系统配置…" : "安装描述文件")
                        .font(.headline)
                }
                .foregroundStyle(theme.primaryButtonForegroundColor(for: colorScheme))
                .frame(maxWidth: .infinity)
                .frame(minHeight: 50)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(theme.primaryColor(for: colorScheme))
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isInstalling)
            .opacity(isInstalling ? 0.78 : 1)
            #if DEBUG
            .accessibilityIdentifier("updater.installProfile")
            #endif

            if let installError {
                Text(installError)
                    .font(.footnote)
                    .foregroundStyle(UpdaterSemanticPalette.redInk(for: colorScheme))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("updater.installError")
            }

            Button {
                isShowingHelp = true
            } label: {
                Text("了解完整传分步骤")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.primaryColor(for: colorScheme))
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 46)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color(.tertiarySystemFill))
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    func installProfileToDevice() {
        guard !isInstalling else { return }
        isInstalling = true
        installError = nil

        service.installProfile { result in
            DispatchQueue.main.async {
                isInstalling = false
                if case .failure(let error) = result {
                    print(error)
                    installError = TunnelErrorText.message(for: error)
                }
            }
        }
    }
}

struct UpdaterWelcomeView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationStack {
            UpdaterWelcomeView(user: CFQNUser())
        }
    }
}
