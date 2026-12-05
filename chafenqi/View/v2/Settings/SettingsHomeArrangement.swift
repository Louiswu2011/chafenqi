//
//  SettingsHomeArrangement.swift
//  chafenqi
//
//  Created by xinyue on 2023/6/6.
//

import SwiftUI

struct SettingsHomeArrangement: View {
    @AppStorage("settingsHomeArrangement") var homeArrangement = "最近动态|Rating分析|出勤记录|排行榜"
    @State private var editMode = EditMode.active
    
    @State private var homeModules: [HomeModuleRow] = []
    
    var body: some View {
        List {
            ForEach(homeModules) { module in
                Text(module.name)
            }
            .onMove { index, newIndex in
                homeModules.move(fromOffsets: index, toOffset: newIndex)
            }
            
        }
        .environment(\.editMode, $editMode)
        .navigationTitle("主页排序")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            homeModules = HomeModuleRow.rows(from: homeArrangement)
        }
        .onDisappear {
            homeArrangement = homeModules.map(\.name).joined(separator: "|")
        }
    }
}

struct SettingsHomeArrangement_Previews: PreviewProvider {
    static var previews: some View {
        SettingsHomeArrangement()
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
