//
//  UpdaterHelpView.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/2/19.
//

import SwiftUI

struct UpdaterHelpView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var isShowingHelp: Bool
    var theme: SongGameTheme = .maimai

    private struct HelpStep: Identifiable {
        let number: Int
        let title: String
        let description: String
        var id: Int { number }
    }

    private let steps: [HelpStep] = [
        HelpStep(
            number: 1,
            title: "打开本地代理开关",
            description: "打开顶部「代理」开关，等待状态变为绿色「已连接」。"
        ),
        HelpStep(
            number: 2,
            title: "复制链接或生成二维码",
            description: "在舞萌DX 或中二节奏卡片中点击「复制链接」，或保存二维码供微信扫码。"
        ),
        HelpStep(
            number: 3,
            title: "在微信内打开链接",
            description: "发给自己（如文件传输助手）后在微信内点击。链接含账号凭证，不要发给他人；若微信提示风险，点击「继续访问」。"
        ),
        HelpStep(
            number: 4,
            title: "等待同步并关闭代理",
            description: "出现成功页后可切回查分器查看实时进度，完成后请及时关闭代理。"
        )
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    stepsCard
                    precautionBanner
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 20)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("传分器帮助")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        isShowingHelp = false
                    }
                    .fontWeight(.semibold)
                }
            }
            .safeAreaInset(edge: .bottom) {
                bottomActionBar
            }
        }
    }

    private var stepsCard: some View {
        VStack(spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                HStack(alignment: .top, spacing: 12) {
                    Text("\(step.number)")
                        .font(.subheadline.weight(.bold).monospacedDigit())
                        .foregroundStyle(theme.primaryColor(for: colorScheme))
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(theme.softTintColor(for: colorScheme)))
                        .padding(.top, 1)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(step.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(step.description)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 15)
                .padding(.vertical, 13)

                if index < steps.count - 1 {
                    Divider()
                        .padding(.leading, 55)
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    private var precautionBanner: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.footnote.weight(.semibold))
                Text("注意事项")
                    .font(.footnote.weight(.semibold))
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("• 代理只影响华立查分域名，其他网络和微信消息照常。")
                Text("• \(UpdaterCopy.linkOpenFailureTip)")
                Text("• 更新完成后请及时关闭代理，防止服务器拥堵及影响到网络的正常使用。")
            }
            .font(.footnote)
            .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(UpdaterSemanticPalette.amberInk(for: colorScheme))
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(UpdaterSemanticPalette.amberSoftBackground(for: colorScheme))
        )
    }

    private var bottomActionBar: some View {
        VStack(spacing: 0) {
            Divider()
            Button {
                isShowingHelp = false
            } label: {
                Text("我知道了")
                    .font(.headline)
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
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 12)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
        .background(.bar)
    }
}

struct UpdaterHelpView_Previews: PreviewProvider {
    static var previews: some View {
        UpdaterHelpView(isShowingHelp: .constant(true))
    }
}
