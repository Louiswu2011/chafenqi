//
//  NotPremiumView.swift
//  chafenqi
//
//  Created by xinyue on 2023/7/7.
//

import SwiftUI

struct NotPremiumView: View {
    /// When provided, the bottom bar offers a direct path to the redeem page.
    var user: CFQNUser?

    private static let afdianURL = URL(string: "https://afdian.com/a/chafenqi")
    private var theme: SongGameTheme { SongGameTheme(currentMode: user?.currentMode ?? 0) }

    var body: some View {
        List {
            Section {
                PremiumHeader()
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }
            Section {
                ForEach(PremiumPerk.all) { perk in
                    PremiumPerkRow(perk: perk)
                }
            }
        }
        .settingsListStyle()
        .navigationTitle("查分器 PRO")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            PremiumBottomBar(user: user, theme: theme, afdianURL: Self.afdianURL)
        }
        .analyticsScreen(name: "promotion_screen")
    }
}

struct PremiumPerk: Identifiable {
    let id: String
    let systemName: String
    let title: String
    let message: String

    static let all: [PremiumPerk] = [
        PremiumPerk(id: "profile", systemName: "person.crop.square", title: "详细个人信息",
                    message: "全面查看各难度等级完成度、已获得的收藏品和人物立绘"),
        PremiumPerk(id: "chart", systemName: "chart.bar.xaxis", title: "单曲历史成绩图表",
                    message: "查询和比较单曲的游玩成绩信息"),
        PremiumPerk(id: "delta", systemName: "clock.arrow.circlepath", title: "出勤记录",
                    message: "精确到每日的出勤详细记录、数据变化和趋势分析"),
        PremiumPerk(id: "widget", systemName: "wrench.and.screwdriver.fill", title: "小组件自定义",
                    message: "用已获得的角色、称号、底板等装饰桌面小组件"),
        PremiumPerk(id: "leaderboard", systemName: "chart.bar.doc.horizontal", title: "国服排行榜",
                    message: "查看Rating、总分、总游玩曲目、榜一获得数的总榜及详细信息"),
        PremiumPerk(id: "team", systemName: "person.3.fill", title: "创建团队",
                    message: "创建、管理自己的团队，并参与每月的团队积分排行榜"),
        PremiumPerk(id: "more", systemName: "ellipsis", title: "更多功能",
                    message: "不定期加入的PRO限定功能"),
    ]
}

private struct PremiumHeader: View {
    var body: some View {
        VStack(spacing: 8) {
            Image("Icon")
                .resizable()
                .scaledToFill()
                .frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color(.separator), lineWidth: 0.5))
                .accessibilityHidden(true)
            Text("查分器 PRO")
                .font(.title2.bold())
            Text("订阅即可解锁以下功能")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }
}

private struct PremiumPerkRow: View {
    let perk: PremiumPerk

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            SettingsIconBadge(systemName: perk.systemName, color: SettingsBadgeColor.blue)
            VStack(alignment: .leading, spacing: 2) {
                Text(perk.title)
                Text(perk.message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

/// Still used by the team introduction page.
struct PremiumInfoBlock: View {
    var imageSystemName: String
    var title: String
    var message: String
    var foregroundColor: Color = .blue
    
    var body: some View {
        HStack {
            Image(systemName: imageSystemName)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 35)
                .foregroundColor(.blue)
                .padding(.trailing, 8)
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.title3)
                    .bold()
                Text(message)
            }
            Spacer()
        }
    }
}

private struct PremiumBottomBar: View {
    let user: CFQNUser?
    let theme: SongGameTheme
    let afdianURL: URL?

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 12) {
            if let afdianURL {
                Link(destination: afdianURL) {
                    Text("前往爱发电订阅")
                }
                .buttonStyle(SettingsPrimaryButtonStyle(theme: theme))
                .shadow(color: theme.primaryColor(for: colorScheme).opacity(0.25), radius: 12, y: 6)
            }
            if let user {
                NavigationLink {
                    RedeemView(user: user)
                } label: {
                    Text("已有兑换码？立即兑换")
                        .font(.subheadline)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity)
        .background(alignment: .bottom) {
            // Fade only, no opaque block: content scrolls underneath without clashing with the buttons.
            LinearGradient(
                colors: [Color(.systemGroupedBackground).opacity(0), Color(.systemGroupedBackground)],
                startPoint: .top, endPoint: .bottom)
                .padding(.top, -24)
                .ignoresSafeArea(edges: .horizontal)
                .allowsHitTesting(false)
        }
    }
}

struct NotPremiumView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationStack { NotPremiumView() }
    }
}
