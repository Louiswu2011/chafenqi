//
//  TeamLobbyView.swift
//  chafenqi
//
//  T2 team lobby shown when the user has not joined a team.
//

import SwiftUI

struct TeamLobbyView: View {
    @Environment(\.colorScheme) private var colorScheme

    @ObservedObject var team: CFQTeam
    @ObservedObject var user: CFQNUser

    @State private var code = ""
    @State private var codeMessage: String?
    @State private var isSearching = false
    @State private var previewTeam: TeamBasicInfo?
    @State private var showCreate = false
    @FocusState private var codeFocused: Bool

    private let tracker = TeamApplicationTracker.shared

    private var theme: SongGameTheme { SongGameTheme(currentMode: user.currentMode) }
    private var tint: Color { theme.primaryColor(for: colorScheme) }

    /// Sorted once when the list changes (see `CFQTeam.listSnapshot`), not on every scroll frame.
    private var recommended: [TeamBasicInfo] { team.listSnapshot.recommended }

    var body: some View {
        ScrollView {
            // Rows sit directly in the lazy stack; each carries its own 16pt page margin.
            LazyVStack(alignment: .leading, spacing: 0) {
                codeCard.padding(.horizontal, 16)
                TeamSectionTitle(text: "推荐团队", strong: true).padding(.horizontal, 16)
                recommendedList
                TeamSectionTitle(text: "自己带队").padding(.horizontal, 16)
                ownTeamRows.padding(.horizontal, 16)
            }
            .teamContentColumn()
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color(.systemGroupedBackground))
        .refreshable {
            await team.refresh(token: user.jwtToken, mode: user.currentMode).value
        }
        .navigationTitle("加入团队")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("创建团队", systemImage: "plus") { showCreate = true }
                    .disabled(team.teamLoadFailed)
                    .teamDebugID("team.create")
            }
        }
        .sheet(item: $previewTeam) { info in
            TeamPreviewSheet(info: info, user: user) {
                code = ""
                codeMessage = nil
            }
        }
        .sheet(isPresented: $showCreate) {
            TeamCreateSheet(team: team, user: user)
        }
    }

    // MARK: Code card

    private var codeCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("输入团队代码").font(.headline)
            Text("向队长要一个 8 位团队代码，即可直接查找并申请加入。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.top, 4)
                .padding(.bottom, 12)
            codeSlots
            HStack(alignment: .center, spacing: 10) {
                Text(codeMessage ?? "")
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityHidden(codeMessage == nil)
                Button(action: search) {
                    if isSearching {
                        ProgressView()
                    } else {
                        Label("查找", systemImage: "magnifyingglass")
                    }
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .tint(tint)
                .foregroundStyle(theme.primaryButtonForegroundColor(for: colorScheme))
                .disabled(code.count != 8 || isSearching || team.teamLoadFailed)
                .teamDebugID("team.search")
            }
            .padding(.top, 12)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(.rect(cornerRadius: 20, style: .continuous))
    }

    private var codeSlots: some View {
        let characters = Array(code)
        return ZStack {
            HStack(spacing: 5) {
                ForEach(0..<8, id: \.self) { index in
                    Text(index < characters.count ? String(characters[index]) : "")
                        .font(.system(.title3, design: .monospaced, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Color(.tertiarySystemFill), in: .rect(cornerRadius: 10, style: .continuous))
                        .overlay {
                            if codeMessage != nil {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(.red, lineWidth: 1.5)
                            } else if codeFocused && index == characters.count && characters.count < 8 {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(tint, lineWidth: 2)
                            }
                        }
                }
            }
            .accessibilityHidden(true)

            TextField("", text: $code)
                .focused($codeFocused)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .keyboardType(.asciiCapable)
                .submitLabel(.search)
                .foregroundStyle(.clear)
                .tint(.clear)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(.rect)
                .accessibilityLabel("团队代码")
                .teamDebugID("team.codeField")
                .onSubmit { if !team.teamLoadFailed { search() } }
                .onChange(of: code) { oldValue, newValue in
                    let cleaned = nextTeamCode(old: oldValue, new: newValue, hasError: codeMessage != nil)
                    if cleaned != newValue { code = cleaned }
                    codeMessage = nil
                }
        }
    }

    // MARK: Recommended

    @ViewBuilder
    private var recommendedList: some View {
        let recommended = self.recommended
        if recommended.isEmpty {
            TeamGroupedCard { recommendedPlaceholder }
                .padding(.horizontal, 16)
        } else {
            ForEach(Array(recommended.enumerated()), id: \.element.id) { index, item in
                recommendedRow(item)
                    .teamGroupedRow(index: index, count: recommended.count)
            }
        }
    }

    @ViewBuilder
    private var recommendedPlaceholder: some View {
        if team.listLoadFailed && !team.isLoading {
            VStack(spacing: 8) {
                Text("推荐团队加载失败")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button("重试", systemImage: "arrow.clockwise") { team.refresh(user: user) }
                    .buttonStyle(.bordered)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
        } else {
            Text(team.isLoading ? "正在加载…" : "暂无推荐团队")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 22)
        }
    }

    private func recommendedRow(_ item: TeamBasicInfo) -> some View {
        let applied = tracker.hasApplied(account: user.teamAccountID, game: user.currentMode, teamId: item.id)
        let metrics = "本月 \(item.currentActivityPoints) 分 · \(TeamActiveText.describe(lastActivityAt: item.lastActivityAt, now: .now))"
        return Button {
            previewTeam = item
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.displayName)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if !item.remarks.isEmpty {
                        Text(item.remarks)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 6) {
                            chips(item, applied: applied)
                            Text(metrics).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 6) { chips(item, applied: applied) }
                            Text(metrics).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    .padding(.top, 5)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
        }
        .buttonStyle(TeamRowButtonStyle())
        .disabled(team.teamLoadFailed)
        .accessibilityElement(children: .combine)
        .accessibilityHint("查看团队详情")
    }

    @ViewBuilder
    private func chips(_ item: TeamBasicInfo, applied: Bool) -> some View {
        if !item.style.isEmpty {
            TeamChip(text: item.style, tone: .tint(theme), compact: true).fixedSize()
        }
        if applied {
            TeamChip(text: "已申请", tone: .green, systemImage: "checkmark", compact: true).fixedSize()
        }
    }

    // MARK: Own team

    private var ownTeamRows: some View {
        TeamGroupedCard {
            Button {
                showCreate = true
            } label: {
                ownRow(
                    systemName: "plus", color: tint, title: "创建团队",
                    subtitle: user.isPremium ? "成为队长，邀请好友并设置组曲挑战" : "需要查分器 PRO")
            }
            .buttonStyle(TeamRowButtonStyle())
            .disabled(team.teamLoadFailed)
            TeamRowDivider(inset: 61)
            NavigationLink {
                TeamLeaderboardPage(team: team, user: user)
            } label: {
                ownRow(
                    systemName: "chart.bar.fill", color: SettingsBadgeColor.amber, title: "团队排行榜",
                    subtitle: "看看本月哪些团队最活跃")
            }
            .buttonStyle(TeamRowButtonStyle())
        }
    }

    private func ownRow(systemName: String, color: Color, title: String, subtitle: String) -> some View {
        HStack(spacing: 12) {
            SettingsIconBadge(systemName: systemName, color: color)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).foregroundStyle(.primary)
                Text(subtitle).font(.footnote).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .frame(minHeight: 48)
    }

    // MARK: Search

    private func search() {
        guard code.count == 8, !isSearching else { return }
        isSearching = true
        codeFocused = false
        let token = user.jwtToken
        let game = user.currentMode
        let query = code
        Task {
            let result = await CFQTeamServer.searchTeam(authToken: token, game: game, teamCode: query)
            switch result {
            case .found(let info): previewTeam = info
            case .notFound: codeMessage = "未找到团队，请核对后重试"
            case .failure(let reason): codeMessage = reason
            }
            isSearching = false
        }
    }
}
