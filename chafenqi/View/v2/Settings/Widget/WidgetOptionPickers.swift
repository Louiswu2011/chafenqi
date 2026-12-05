//
//  WidgetOptionPickers.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/7/31.
//

import SwiftUI
import UIKit

struct WidgetMediumBgPicker: View {
    @Binding var currentPreviewType: WidgetPreviewTypeOption
    @Binding var maiMediumBackground: WidgetMediumBackgroundOption
    @Binding var chuMediumBackground: WidgetMediumBackgroundOption
    @Binding var currentWidgetSettings: WidgetData.Customization

    var body: some View {
        let isMaimai = currentPreviewType == .maimai
        let background = isMaimai ? $maiMediumBackground : $chuMediumBackground
        let stored = isMaimai ? $currentWidgetSettings.maiColor : $currentWidgetSettings.chuColor
        Picker("背景", selection: background) {
            ForEach(WidgetMediumBackgroundOption.allCases) { value in
                Text(value.rawValue)
                    .tag(value)
            }
        }
        switch background.wrappedValue {
        case .color:
            ColorPicker("填充色", selection: selection(in: stored, index: 0, count: 1))
        case .gradient:
            ColorPicker("顶部颜色", selection: selection(in: stored, index: 0, count: 2))
            ColorPicker("底部颜色", selection: selection(in: stored, index: 1, count: 2))
        case .defaultBg:
            EmptyView()
        }
    }

    private func selection(in stored: Binding<[[CGFloat]]?>, index: Int, count: Int) -> Binding<Color> {
        Binding {
            WidgetData.Customization.backgroundColors(stored.wrappedValue)[orNil: index] ?? .black
        } set: { color in
            let cgColor = color.cgColor ?? UIColor(color).cgColor
            guard let rgba = WidgetData.Customization.rgba(from: cgColor) else { return }
            let saved = WidgetData.Customization.normalizedRGBA(stored.wrappedValue)
            var colors = (0..<count).map { saved[orNil: $0] ?? [0, 0, 0, 1] }
            colors[index] = rgba
            stored.wrappedValue = colors
        }
    }
}

struct WidgetLargeBgPicker: View {
    @ObservedObject var user: CFQNUser
    
    @Binding var currentPreviewType: WidgetPreviewTypeOption
    @Binding var maiBackground: WidgetBackgroundOption
    @Binding var chuBackground: WidgetBackgroundOption
    @Binding var selectedChuBg: UserChunithmNameplateEntry?
    @Binding var selectedMaiBg: UserMaimaiFrameEntry?
    
    @State var maiBgBlur: Double = 0.0
    @State var chuBgBlur: Double = 0.0
    
    let blurUpperbound = 10.0
    
    @Binding var currentWidgetSettings: WidgetData.Customization
    
    var body: some View {
        Picker("背景", selection: currentPreviewType == .maimai ? $maiBackground : $chuBackground) {
            ForEach(WidgetBackgroundOption.allCases) { value in
                Text(value.rawValue)
                    .tag(value)
            }
        }
        .onChange(of: maiBackground) { newValue in
            if newValue == .defaultBg {
                currentWidgetSettings.maiBgUrl = ""
            } else if newValue == .plate {
                currentWidgetSettings.maiBgUrl = user.maimai.extra.frames.first { $0.current }?.url
            }
        }
        .onChange(of: chuBackground) { newValue in
            if newValue == .defaultBg {
                currentWidgetSettings.chuBgUrl = ""
            } else if newValue == .plate {
                currentWidgetSettings.chuBgUrl = user.chunithm.extra.nameplates.first { $0.current }?.url
            }
        }
        if currentPreviewType == .maimai && maiBackground == .custom {
            NavigationLink {
                WidgetBgCustomSelectionView(availableMaiBgs: user.maimai.extra.frames, selectedChuBg: $selectedChuBg, selectedMaiBg: $selectedMaiBg)
            } label: {
                HStack {
                    Text("选择背景...")
                    Spacer()
                    Text("\(selectedMaiBg?.name ?? "")")
                        .foregroundColor(.gray)
                        .lineLimit(1)
                }
            }
            .onChange(of: selectedMaiBg) { bg in
                if let selected = bg {
                    currentWidgetSettings.maiBgUrl = selected.url
                }
            }
        } else if currentPreviewType == .chunithm && chuBackground == .custom {
            NavigationLink {
                WidgetBgCustomSelectionView(availableChuBgs: user.chunithm.extra.nameplates, selectedChuBg: $selectedChuBg, selectedMaiBg: $selectedMaiBg)
            } label: {
                HStack {
                    Text("选择背景...")
                    Spacer()
                    Text("\(selectedChuBg?.name ?? "")")
                        .foregroundColor(.gray)
                        .lineLimit(1)
                }
            }
            .onChange(of: selectedChuBg) { bg in
                if let selected = bg {
                    currentWidgetSettings.chuBgUrl = selected.url
                }
            }
        }
        if currentPreviewType == .maimai && maiBackground != .defaultBg {
            HStack {
                Text("模糊度")
                Spacer()
                Slider(value: $maiBgBlur, in: 0.0...blurUpperbound)
            }
            .onAppear {
                maiBgBlur = currentWidgetSettings.maiBgBlur ?? 0.0
            }
            .onChange(of: maiBgBlur) { newValue in
                currentWidgetSettings.maiBgBlur = newValue
            }
        } else if currentPreviewType == .chunithm && chuBackground != .defaultBg {
            HStack {
                Text("模糊度")
                Spacer()
                Slider(value: $chuBgBlur, in: 0.0...blurUpperbound)
            }
            .onAppear {
                chuBgBlur = currentWidgetSettings.chuBgBlur ?? 0.0
            }
            .onChange(of: chuBgBlur) { newValue in
                currentWidgetSettings.chuBgBlur = newValue
            }
        }
    }
}

struct WidgetCharPicker: View {
    @ObservedObject var user: CFQNUser
    
    @Binding var currentPreviewType: WidgetPreviewTypeOption
    @Binding var maiChar: WidgetCharacterOption
    @Binding var chuChar: WidgetCharacterOption
    @Binding var selectedMaiChar: UserMaimaiCharacterEntry?
    @Binding var selectedChuChar: UserChunithmCharacterEntry?
    
    @Binding var currentWidgetSettings: WidgetData.Customization
    
    var body: some View {
        Picker("人物", selection: currentPreviewType == .maimai ? $maiChar : $chuChar) {
            ForEach(WidgetCharacterOption.allCases) { value in
                Text(value.rawValue)
                    .tag(value)
            }
        }
        .onChange(of: maiChar) { newValue in
            if newValue == .defaultChar {
                currentWidgetSettings.maiCharUrl = ""
            } else if newValue == .captain {
                currentWidgetSettings.maiCharUrl = user.maimai.info.last?.charUrl
            }
        }
        .onChange(of: chuChar) { newValue in
            if newValue == .defaultChar {
                currentWidgetSettings.chuCharUrl = ""
            } else if newValue == .captain {
                currentWidgetSettings.chuCharUrl = user.chunithm.info.last?.charUrl
            }
        }
        .onChange(of: selectedMaiChar) { char in
            if let selected = char {
                currentWidgetSettings.maiCharUrl = selected.url
            }
        }
        .onChange(of: selectedChuChar) { char in
            if let selected = char {
                currentWidgetSettings.chuCharUrl = selected.url
            }
        }
        if currentPreviewType == .maimai && maiChar == .custom {
            NavigationLink {
                WidgetCharCustomSelectionView(availableMaiChars: user.maimai.extra.characters, selectedChuChar: $selectedChuChar, selectedMaiChar: $selectedMaiChar)
            } label: {
                HStack {
                    Text("选择人物...")
                    Spacer()
                    Text("\(selectedMaiChar?.name ?? "")")
                        .foregroundColor(.gray)
                        .lineLimit(1)
                }
            }
        } else if currentPreviewType == .chunithm && chuChar == .custom {
            NavigationLink {
                WidgetCharCustomSelectionView(availableChuChars: user.chunithm.extra.characters, selectedChuChar: $selectedChuChar, selectedMaiChar: $selectedMaiChar)
            } label: {
                HStack {
                    Text("选择人物...")
                    Spacer()
                    Text("\(selectedChuChar?.name ?? "")")
                        .foregroundColor(.gray)
                        .lineLimit(1)
                }
            }
        }
    }
}
