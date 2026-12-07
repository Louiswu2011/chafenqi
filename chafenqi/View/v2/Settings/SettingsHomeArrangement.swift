//
//  SettingsHomeArrangement.swift
//  chafenqi
//
//  Created by xinyue on 2023/6/6.
//

import SwiftUI
import AlertToast

struct SettingsHomeArrangement: View {
    @AppStorage("settingsHomeArrangement") private var homeArrangement = HomeArrangementLogic.defaultArrangement
    @ObservedObject private var toastModel = AlertToastModel.shared

    var body: some View {
        List {
            Section {
                ForEach(HomeModuleRow.rows(from: homeArrangement)) { module in
                    SettingsRowLabel(
                        title: LocalizedStringKey(module.name),
                        subtitle: HomeArrangementLogic.summary(for: module.name),
                        systemName: HomeArrangementLogic.symbol(for: module.name),
                        color: Self.color(for: module.name))
                }
                .onMove(perform: move)
            } footer: {
                Text("拖动右侧把手调整顺序，主页会立即按新顺序显示。")
            }
        }
        .environment(\.editMode, .constant(.active))
        .environment(\.defaultMinListRowHeight, 48)
        .navigationTitle("主页排序")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("重置", action: reset)
                    .disabled(HomeArrangementLogic.isDefault(homeArrangement))
            }
        }
        .toast(isPresenting: $toastModel.show, duration: 1, tapToDismiss: true) {
            toastModel.toast
        }
    }

    /// 移动后立即写回，不依赖页面消失。
    private func move(from source: IndexSet, to destination: Int) {
        var rows = HomeModuleRow.rows(from: homeArrangement)
        rows.move(fromOffsets: source, toOffset: destination)
        homeArrangement = HomeArrangementLogic.arrangement(from: rows)
    }

    private func reset() {
        withAnimation(.snappy) { homeArrangement = HomeArrangementLogic.defaultArrangement }
        toastModel.toast = AlertToast(displayMode: .hud, type: .complete(.green), title: "已恢复默认主页排序")
    }

    private static func color(for module: String) -> Color {
        switch module {
        case "最近动态": SettingsBadgeColor.blue
        case "Rating分析": SettingsBadgeColor.green
        case "出勤记录": SettingsBadgeColor.orange
        case "排行榜": SettingsBadgeColor.amber
        default: SettingsBadgeColor.slate
        }
    }
}

struct HomeModuleRow: Identifiable {
    struct ID: Hashable {
        let name: String
        let occurrence: Int
    }

    let id: ID
    var name: String { id.name }

    static func rows(from arrangement: String) -> [Self] {
        var occurrences: [String: Int] = [:]
        return arrangement.components(separatedBy: "|").map { name in
            let occurrence = occurrences[name, default: 0]
            occurrences[name] = occurrence + 1
            return Self(id: ID(name: name, occurrence: occurrence))
        }
    }
}

#Preview {
    NavigationStack { SettingsHomeArrangement() }
}
