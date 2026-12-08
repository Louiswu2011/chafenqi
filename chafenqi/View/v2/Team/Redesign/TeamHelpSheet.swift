//
//  TeamHelpSheet.swift
//  chafenqi
//
//  T5 team help and the T14 scoring rules share one sheet layout.
//

import SwiftUI

struct TeamHelpItem: Identifiable {
    let id: String
    let systemName: String
    let color: Color
    let title: String
    let detail: String
}

extension TeamHelpItem {
    static let team: [TeamHelpItem] = [
        .init(id: "info", systemName: "info.circle.fill", color: SettingsBadgeColor.blue, title: "团队信息",
              detail: "页面顶部显示团队积分、排名、人数与团队代码。把团队代码发给好友，对方即可申请加入。"),
        .init(id: "members", systemName: "person.2.fill", color: SettingsBadgeColor.green, title: "成员",
              detail: "可按贡献积分、Rating、加入时间或最近游玩排序，轻点成员查看详细资料。"),
        .init(id: "activity", systemName: "clock.fill", color: SettingsBadgeColor.slate, title: "动态",
              detail: "记录成员加入或离开、团队资料修改、组曲更新与挑战完成等事件。"),
        .init(id: "course", systemName: "list.bullet.rectangle.fill", color: SettingsBadgeColor.indigo, title: "组曲挑战",
              detail: "在 1 PC 内按顺序连续游玩 3 张指定谱面并传分，即可参加队内排行。生命值耗尽视为未通过。"),
        .init(id: "bulletin", systemName: "message.fill", color: SettingsBadgeColor.orange, title: "留言板",
              detail: "留言对所有成员可见。你可以删除自己的留言，队长可以置顶或删除任意留言。"),
        .init(id: "limit", systemName: "person.3.fill", color: SettingsBadgeColor.purple, title: "人数与会员",
              detail: "每个团队最多 20 人。队长的会员过期后团队仍可正常使用，但暂时无法通过新的加入申请。")
    ]

    static let leaderboard: [TeamHelpItem] = [
        .init(id: "play", systemName: "paperplane.fill", color: SettingsBadgeColor.blue, title: "游玩并传分",
              detail: "加入团队后，每次在机台游玩并成功传分都会为团队累积积分。"),
        .init(id: "season", systemName: "calendar", color: SettingsBadgeColor.red, title: "按月赛季",
              detail: "积分以自然月为赛季统计，每月 1 日 0 点重置。"),
        .init(id: "event", systemName: "rosette", color: SettingsBadgeColor.amber, title: "赛季活动",
              detail: "赛季内会不定期举办积分活动，详情显示在排行榜顶部。"),
        .init(id: "rule", systemName: "info.circle.fill", color: SettingsBadgeColor.slate, title: "积分规则",
              detail: "单次传分可获得的积分与本次游玩的曲目数和成绩有关。")
    ]
}

struct TeamHelpSheet: View {
    enum Kind {
        case team
        case leaderboard

        var title: String { self == .team ? "团队帮助" : "积分规则" }
        var items: [TeamHelpItem] { self == .team ? TeamHelpItem.team : TeamHelpItem.leaderboard }
        var detents: Set<PresentationDetent> { self == .team ? [.large] : [.medium, .large] }
    }

    @Environment(\.dismiss) private var dismiss

    var kind: Kind = .team

    var body: some View {
        NavigationStack {
            List(kind.items) { item in
                HStack(alignment: .top, spacing: 12) {
                    SettingsIconBadge(systemName: item.systemName, color: item.color)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.title).font(.callout.weight(.semibold))
                        Text(item.detail)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
                .accessibilityElement(children: .combine)
            }
            .settingsListStyle()
            .navigationTitle(kind.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }.fontWeight(.semibold)
                }
            }
        }
        .presentationDetents(kind.detents)
        .presentationDragIndicator(.visible)
    }
}

#Preview {
    TeamHelpSheet()
}
