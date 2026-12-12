//
//  SponsorView.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/3/20.
//

import SwiftUI

struct SponsorView: View {
    private enum Phase {
        case loading, loaded, failed
    }

    @State private var sponsors: [String] = []
    @State private var phase = Phase.loading
    @State private var expanded = false
    @State private var reloadToken = 0

    var body: some View {
        List {
            Section("技术支持") {
                LabeledContent("SoreHait", value: "代码级指导")
                LabeledContent("bakapiano", value: "国服代理传分方案")
                LabeledContent("Diving-Fish", value: "数据支持")
                LabeledContent("sdvx.in", value: "中二侧谱面数据")
            }
            .fontWeight(.semibold)

            Section("美术支持") {
                LabeledContent("0Shu", value: "App 图标设计")
                LabeledContent("C.C.Duck", value: "配色方案")
            }
            .fontWeight(.semibold)

            sponsorSection
        }
        .settingsListStyle()
        .navigationTitle("鸣谢")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: reloadToken) { await load() }
    }

    @ViewBuilder
    private var sponsorSection: some View {
        Section {
            switch phase {
            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            case .failed:
                HStack {
                    Label("名单加载失败", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("重试") {
                        phase = .loading
                        reloadToken += 1
                    }
                    .buttonStyle(.borderless)
                }
            case .loaded:
                SponsorFlowLayout(spacing: 8) {
                    ForEach(SponsorLogic.visible(sponsors, expanded: expanded), id: \.self) { name in
                        Text(name)
                            .font(.subheadline)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(.fill.tertiary, in: Capsule())
                    }
                }
                .padding(.vertical, 4)
                if SponsorLogic.canCollapse(sponsors) {
                    Button {
                        withAnimation(.snappy) { expanded.toggle() }
                    } label: {
                        Text(expanded ? "收起部分名单" : "展开全部 \(sponsors.count) 位赞助者")
                            .frame(maxWidth: .infinity)
                    }
                }
            }
        } header: {
            HStack {
                Text("爱发电赞助人员")
                Spacer()
                if phase == .loaded {
                    Text("共 \(sponsors.count) 位").monospacedDigit()
                }
            }
        } footer: {
            Text("排名不分先后，默认显示爱发电昵称。")
        }
    }

    private func load() async {
        guard let url = URL(string: "\(CFQServer.serverAddress)api/stat/sponsor") else {
            phase = .failed
            return
        }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let raw = try JSONDecoder().decode([String].self, from: data)
            guard !Task.isCancelled else { return }
            sponsors = SponsorLogic.prepare(raw)
            phase = .loaded
        } catch {
            guard !Task.isCancelled else { return }
            phase = .failed
        }
    }
}

#Preview {
    NavigationStack { SponsorView() }
}
