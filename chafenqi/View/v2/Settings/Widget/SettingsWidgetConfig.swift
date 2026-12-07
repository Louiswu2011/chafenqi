//
//  SettingsWidgetConfig.swift
//  chafenqi
//
//  Created by xinyue on 2023/7/5.
//

import SwiftUI
import WidgetKit
import AlertToast

enum WidgetBackgroundOption: String, CaseIterable, Identifiable, Hashable {
    var id: Self {
        return self
    }
    
    case plate = "当前背景版"
    case custom = "自定义"
    case defaultBg = "默认"
}

enum WidgetMediumBackgroundOption: String, CaseIterable, Identifiable, Hashable {
    var id: Self {
        return self
    }
    
    case defaultBg = "默认"
    case gradient = "渐变色"
    case color = "纯色"
}

enum WidgetCharacterOption: String, CaseIterable, Identifiable, Hashable {
    var id: Self {
        return self
    }
    
    case captain = "当前队长/角色"
    case custom = "自定义"
    case defaultChar = "默认"
}

enum WidgetPreviewTypeOption: String, CaseIterable, Identifiable, Hashable {
    var id : Self {
        return self
    }
    
    case chunithm = "中二节奏NEW"
    case maimai = "舞萌DX"
}

enum WidgetPreviewSizeOption: CaseIterable, Identifiable, Hashable {
    var id: Self {
        return self
    }
    
    case medium
    case large
}

struct SettingsWidgetConfig: View {
    @ObservedObject var user: CFQNUser
    @ObservedObject private var toastModel = AlertToastModel.shared

    @State private var didLoad = false
    @State private var customization = true
    /// The last applied state; "dirty" means the current state differs from it.
    @State private var baseline = WidgetData.Customization()
    @State private var baselineEnabled = true
    @State private var isApplying = false

    @State private var maiBackground: WidgetBackgroundOption = .defaultBg
    @State private var chuBackground: WidgetBackgroundOption = .defaultBg
    @State private var maiMediumBackground: WidgetMediumBackgroundOption = .defaultBg
    @State private var chuMediumBackground: WidgetMediumBackgroundOption = .defaultBg

    @State private var maiChar: WidgetCharacterOption = .defaultChar
    @State private var chuChar: WidgetCharacterOption = .defaultChar

    @State private var selectedChuBg: UserChunithmNameplateEntry?
    @State private var selectedMaiBg: UserMaimaiFrameEntry?

    @State private var selectedMaiChar: UserMaimaiCharacterEntry?
    @State private var selectedChuChar: UserChunithmCharacterEntry?

    @State private var currentPreviewType: WidgetPreviewTypeOption = .maimai
    @State private var currentPreviewSize: WidgetPreviewSizeOption = .medium

    @Binding var currentWidgetSettings: WidgetData.Customization

    private var isDirty: Bool {
        didLoad && (currentWidgetSettings != baseline || customization != baselineEnabled)
    }

    /// Index into `darkModes`: chu big, chu small, mai big, mai small.
    private var lightTextIndex: Int {
        switch (currentPreviewType, currentPreviewSize) {
        case (.chunithm, .large): 0
        case (.chunithm, .medium): 1
        case (.maimai, .large): 2
        case (.maimai, .medium): 3
        }
    }

    var body: some View {
        List {
            Section {
                Toggle(isOn: $customization.animation(.snappy)) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("启用自定义样式")
                        Text(customization ? "按下方设置显示小组件" : "关闭后小组件使用默认配色")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if customization && didLoad {
                Section {
                    VStack(spacing: 14) {
                        HStack(spacing: 8) {
                            Picker("游戏", selection: $currentPreviewType) {
                                Text("舞萌DX").tag(WidgetPreviewTypeOption.maimai)
                                Text("中二节奏").tag(WidgetPreviewTypeOption.chunithm)
                            }
                            Picker("尺寸", selection: $currentPreviewSize) {
                                Text("2×2").tag(WidgetPreviewSizeOption.medium)
                                Text("2×4").tag(WidgetPreviewSizeOption.large)
                            }
                        }
                        .pickerStyle(.segmented)

                        preview
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .frame(maxWidth: .infinity)
                    }
                    .padding(.vertical, 4)
                }

                Section("样式") {
                    if currentPreviewSize == .large {
                        WidgetLargeBgPicker(user: user, currentPreviewType: $currentPreviewType, maiBackground: $maiBackground, chuBackground: $chuBackground, selectedChuBg: $selectedChuBg, selectedMaiBg: $selectedMaiBg, currentWidgetSettings: $currentWidgetSettings)
                    } else {
                        WidgetMediumBgPicker(currentPreviewType: $currentPreviewType, maiMediumBackground: $maiMediumBackground, chuMediumBackground: $chuMediumBackground, currentWidgetSettings: $currentWidgetSettings)
                    }

                    WidgetCharPicker(user: user, currentPreviewType: $currentPreviewType, maiChar: $maiChar, chuChar: $chuChar, selectedMaiChar: $selectedMaiChar, selectedChuChar: $selectedChuChar, currentWidgetSettings: $currentWidgetSettings)

                    Toggle(isOn: $currentWidgetSettings.darkModes[lightTextIndex]) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("使用浅色文字")
                            Text("搭配深色背景板时开启，以保证清晰可读")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .onAppear {
            guard !didLoad else { return }
            loadSettings()
            customization = currentWidgetSettings != WidgetData.Customization()
            baseline = currentWidgetSettings
            baselineEnabled = customization
            didLoad = true
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("应用") {
                    Task { await apply() }
                }
                .disabled(!isDirty || isApplying)
            }
        }
        .settingsListStyle()
        .navigationTitle("小组件")
        .navigationBarTitleDisplayMode(.inline)
        .toast(isPresenting: $toastModel.show, duration: 1, tapToDismiss: true) {
            toastModel.toast
        }
    }

    @ViewBuilder
    private var preview: some View {
        switch currentPreviewSize {
        case .medium:
            WidgetMediumPreview(previewType: currentPreviewType, config: $currentWidgetSettings, user: user)
        case .large:
            WidgetLargePreview(previewType: currentPreviewType, config: $currentWidgetSettings, user: user)
        }
    }

    private func apply() async {
        isApplying = true
        defer { isApplying = false }
        if !customization {
            currentWidgetSettings = WidgetData.Customization()
            loadSettings()
        }
        do {
            user.widgetCustom = try JSONEncoder().encode(currentWidgetSettings)
        } catch {
            toastModel.toast = AlertToast(displayMode: .hud, type: .error(.red), title: "保存失败")
            return
        }
        baseline = currentWidgetSettings
        baselineEnabled = customization
        do {
            try await user.syncWidget()
            toastModel.toast = AlertToast(displayMode: .hud, type: .complete(.green), title: "小组件样式已应用")
        } catch {
            toastModel.toast = AlertToast(displayMode: .hud, type: .error(.red), title: "同步小组件数据失败")
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    func makeSettings() {
        var config = WidgetData.Customization()
        if user.maimai.isNotEmpty {
            switch maiBackground {
            case .plate:
                config.maiBgUrl = user.maimai.extra.frames.first { $0.current }?.url
            case .custom:
                config.maiBgUrl = selectedMaiBg?.url
            case .defaultBg:
                config.maiBgUrl = ""
            }
            switch maiChar {
            case .captain:
                config.maiCharUrl = user.maimai.extra.characters.first { $0.current }?.url
            case .custom:
                config.maiCharUrl = selectedMaiChar?.url
            case .defaultChar:
                config.maiCharUrl = ""
            }
        }
        if user.chunithm.isNotEmpty {
            switch chuBackground {
            case .plate:
                config.chuBgUrl = user.chunithm.extra.nameplates.first { $0.current }?.url
            case .custom:
                config.chuBgUrl = selectedChuBg?.url
            case .defaultBg:
                config.chuBgUrl = ""
            }
            switch chuChar {
            case .captain:
                config.chuCharUrl = user.chunithm.extra.nameplates.first { $0.current }?.url
            case .custom:
                config.chuCharUrl = selectedChuChar?.url
            case .defaultChar:
                config.chuCharUrl = ""
            }
        }
        currentWidgetSettings = config
    }
    
    func loadSettings() {
        if let char = currentWidgetSettings.maiCharUrl, let first = user.maimai.extra.characters.first(where: { $0.current }), char == first.url {
            maiChar = .captain
        } else if currentWidgetSettings.maiCharUrl != nil {
            maiChar = .custom
        } else {
            maiChar = .defaultChar
        }
        if let bg = currentWidgetSettings.maiBgUrl, let current = user.maimai.extra.frames.first(where: { $0.current }), bg == current.url {
            maiBackground = .plate
        } else if currentWidgetSettings.maiBgUrl != nil {
            maiBackground = .custom
        } else {
            maiBackground = .defaultBg
        }
        switch WidgetData.Customization.normalizedRGBA(currentWidgetSettings.maiColor).count {
        case 0: maiMediumBackground = .defaultBg
        case 1: maiMediumBackground = .color
        default: maiMediumBackground = .gradient
        }
        
        if let char = currentWidgetSettings.chuCharUrl, let first = user.chunithm.extra.characters.first(where: { $0.current }), char == first.url {
            chuChar = .captain
        } else if currentWidgetSettings.chuCharUrl != nil {
            chuChar = .custom
        } else {
            chuChar = .defaultChar
        }
        if let bg = currentWidgetSettings.chuBgUrl, let first = user.chunithm.extra.nameplates.first(where: { $0.current }), bg == first.url {
            chuBackground = .plate
        } else if currentWidgetSettings.chuBgUrl != nil {
            chuBackground = .custom
        } else {
            chuBackground = .defaultBg
        }
        switch WidgetData.Customization.normalizedRGBA(currentWidgetSettings.chuColor).count {
        case 0: chuMediumBackground = .defaultBg
        case 1: chuMediumBackground = .color
        default: chuMediumBackground = .gradient
        }
    }
}
