//
//  SettingsChartPreviewView.swift
//  chafenqi
//
//  谱面预览设置：默认播放偏好（仅持久化，播放器尚未读取）与皮肤包/缓存管理。
//

import SwiftUI
import AlertToast

struct SettingsChartPreviewView: View {
    enum AudioPolicy: String, CaseIterable, Identifiable {
        case always, wifi, muted

        var id: Self { self }

        var title: LocalizedStringKey {
            switch self {
            case .always: "自动下载"
            case .wifi: "仅 Wi-Fi"
            case .muted: "默认静音"
            }
        }
    }

    @AppStorage("chartPreviewDefaultSpeed") private var speed = 5.0
    @AppStorage("chartPreviewDefaultAudioPolicy") private var audioPolicy = AudioPolicy.always
    @AppStorage("chartPreviewDefaultFullscreen") private var opensFullscreen = false

    @ObservedObject private var toastModel = AlertToastModel.shared
    @State private var model = SettingsChartPreviewModel()
    @State private var confirmClearCache = false
    @State private var confirmDeleteSkin = false

    var body: some View {
        List {
            Section("默认播放偏好") {
                Stepper(value: $speed, in: 1...10, step: 0.5) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("默认流速")
                            Text("新打开谱面时的初始下落速度")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        Text(speed, format: .number.precision(.fractionLength(1)))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
                VStack(alignment: .leading, spacing: 10) {
                    Text("音频加载策略")
                    Picker("音频加载策略", selection: $audioPolicy) {
                        ForEach(AudioPolicy.allCases) { policy in
                            Text(policy.title).tag(policy)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                .padding(.vertical, 2)
                Toggle("默认全屏打开", isOn: $opensFullscreen)
            }

            Section("资源与缓存管理") {
                skinRow
                if model.skinVersion != nil {
                    Button(role: .destructive) {
                        confirmDeleteSkin = true
                    } label: {
                        SettingsRowLabel(
                            title: "删除本地皮肤包", systemName: "trash.fill", color: SettingsBadgeColor.red,
                            trailing: Self.sizeText(model.skinSize))
                    }
                    .foregroundStyle(.red)
                }
                Button(role: .destructive) {
                    confirmClearCache = true
                } label: {
                    SettingsRowLabel(
                        title: "清空谱面与音频缓存", subtitle: "不影响已下载的皮肤包与歌曲封面",
                        systemName: "trash.fill", color: SettingsBadgeColor.red,
                        trailing: model.hasLoaded ? Self.sizeText(model.cacheSize) : nil)
                }
                .foregroundStyle(.red)
                .disabled(model.hasLoaded && model.cacheSize == 0)
            }
            .alert("清空谱面与音频缓存？", isPresented: $confirmClearCache) {
                Button("取消", role: .cancel) {}
                Button("清空", role: .destructive) {
                    Task {
                        let ok = await model.clearCache()
                        report(ok, success: "已清空缓存", failure: "清空缓存失败")
                    }
                }
            } message: {
                Text("已缓存的谱面与音频将被删除，之后打开预览时会重新下载。")
            }
        }
        .environment(\.defaultMinListRowHeight, 48)
        .navigationTitle("谱面预览")
        .navigationBarTitleDisplayMode(.inline)
        .alert("删除皮肤包？", isPresented: $confirmDeleteSkin) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                Task {
                    let ok = await model.deleteSkin()
                    report(ok, success: "已删除皮肤包", failure: "删除皮肤包失败")
                }
            }
        } message: {
            Text("删除后预览将使用默认基础绘制，可随时重新下载。")
        }
        .task { await model.refresh() }
        .toast(isPresenting: $toastModel.show, duration: 1, tapToDismiss: true) {
            toastModel.toast
        }
    }

    private var skinRow: some View {
        HStack {
            SettingsRowLabel(
                title: "谱面皮肤包", subtitle: skinSubtitle,
                systemName: "paintpalette.fill", color: SettingsBadgeColor.purple)
            Spacer(minLength: 8)
            if model.isDownloadingSkin {
                ProgressView()
            } else {
                Button(model.skinVersion == nil ? "下载皮肤" : "重新下载") {
                    Task {
                        let result = await model.downloadSkin(reinstall: model.skinVersion != nil)
                        report(result == .installed, success: "皮肤包已更新", failure: "下载失败，请检查网络后重试")
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
    }

    private var skinSubtitle: String {
        guard model.hasLoaded else { return "" }
        guard let version = model.skinVersion else { return "未下载 · 将使用默认基础绘制" }
        return "已下载 \(version) · 占用 \(Self.sizeText(model.skinSize))"
    }

    private func report(_ ok: Bool, success: String, failure: String) {
        toastModel.toast = ok
            ? AlertToast(displayMode: .hud, type: .complete(.green), title: success)
            : AlertToast(displayMode: .hud, type: .error(.red), title: failure)
    }

    private static func sizeText(_ bytes: Int64) -> String {
        bytes.formatted(.byteCount(style: .file))
    }
}

#Preview {
    NavigationStack { SettingsChartPreviewView() }
}
