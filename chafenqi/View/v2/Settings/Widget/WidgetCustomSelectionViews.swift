//
//  WidgetCustomSelectionViews.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/7/31.
//

import SwiftUI

/// 选择小组件背景板（中二名牌版 / 舞萌背景框）。点按即写回并返回。
struct WidgetBgCustomSelectionView: View {
    @Environment(\.dismiss) private var dismiss

    var availableChuBgs: [UserChunithmNameplateEntry]? = nil
    var availableMaiBgs: [UserMaimaiFrameEntry]? = nil

    @Binding var selectedChuBg: UserChunithmNameplateEntry?
    @Binding var selectedMaiBg: UserMaimaiFrameEntry?

    var body: some View {
        List {
            if let entries = availableChuBgs {
                Section("已获得的中二节奏名牌版") {
                    ForEach(entries, id: \.url) { nameplate in
                        WidgetAssetRow(
                            imageURL: nameplate.url, name: nameplate.name, detail: nil,
                            isCurrent: false, isSelected: selectedChuBg?.url == nameplate.url, wideThumbnail: true
                        ) {
                            selectedChuBg = nameplate
                            dismiss()
                        }
                    }
                }
            } else if let entries = availableMaiBgs {
                Section("已获得的舞萌DX 背景板") {
                    ForEach(entries, id: \.url) { frame in
                        WidgetAssetRow(
                            imageURL: frame.url, name: frame.name, detail: frame.description,
                            isCurrent: false, isSelected: selectedMaiBg?.url == frame.url, wideThumbnail: true
                        ) {
                            selectedMaiBg = frame
                            dismiss()
                        }
                    }
                }
            }
        }
        .settingsListStyle()
        .navigationTitle("选择背景板")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 选择小组件角色立绘。点按即写回并返回。
struct WidgetCharCustomSelectionView: View {
    @Environment(\.dismiss) private var dismiss

    var availableChuChars: [UserChunithmCharacterEntry]?
    var availableMaiChars: [UserMaimaiCharacterEntry]?

    @Binding var selectedChuChar: UserChunithmCharacterEntry?
    @Binding var selectedMaiChar: UserMaimaiCharacterEntry?

    var body: some View {
        List {
            if let entries = availableChuChars {
                Section("已获得的中二角色") {
                    ForEach(entries, id: \.name) { character in
                        WidgetAssetRow(
                            imageURL: character.url, name: character.name, detail: "LV \(character.rank)",
                            isCurrent: character.current, isSelected: selectedChuChar?.name == character.name,
                            wideThumbnail: false
                        ) {
                            selectedChuChar = character
                            dismiss()
                        }
                    }
                }
            } else if let entries = availableMaiChars {
                Section("已获得的旅行伙伴") {
                    ForEach(entries, id: \.url) { char in
                        WidgetAssetRow(
                            imageURL: char.url, name: char.name, detail: "\(char.level)",
                            isCurrent: false, isSelected: selectedMaiChar?.url == char.url, wideThumbnail: false
                        ) {
                            selectedMaiChar = char
                            dismiss()
                        }
                    }
                }
            }
        }
        .settingsListStyle()
        .navigationTitle("选择角色立绘")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct WidgetAssetRow: View {
    let imageURL: String
    let name: String
    let detail: String?
    let isCurrent: Bool
    let isSelected: Bool
    let wideThumbnail: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                thumbnail
                    .frame(width: wideThumbnail ? 88 : 52, height: 52)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(name).fontWeight(.semibold).lineLimit(1)
                        if isCurrent { SettingsTextCapsule(text: "当前") }
                    }
                    if let detail, !detail.isEmpty {
                        Text(detail)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
                Spacer(minLength: 8)
                if isSelected {
                    Image(systemName: "checkmark")
                        .fontWeight(.semibold)
                        .foregroundStyle(SettingsBadgeColor.blue)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private var thumbnail: some View {
        if let url = URL(string: imageURL) {
            AsyncImage(url: url, maxPixelSize: 240, placeholder: { ProgressView() }, image: { img in
                Image(uiImage: img).resizable()
            })
            .aspectRatio(contentMode: .fit)
        } else {
            Rectangle().fill(.fill.tertiary)
        }
    }
}
