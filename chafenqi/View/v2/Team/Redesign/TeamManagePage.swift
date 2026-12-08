//
//  TeamManagePage.swift
//  chafenqi
//
//  T10 team management (leader): profile rows with edit sheets, promotable switch, course,
//  members and pending requests, team code, disband.
//

import SwiftUI

enum TeamManageRoute: Hashable {
    case course, members, pending
}

struct TeamManagePage: View {
    @Environment(\.colorScheme) private var colorScheme

    @ObservedObject var team: CFQTeam
    @ObservedObject var user: CFQNUser
    /// Pops every management page (used after the leadership moved away).
    let popToHome: () -> Void

    @State private var editing: TeamProfileField?
    @State private var promotable = false
    @State private var showNameLocked = false
    @State private var showRotateConfirm = false
    @State private var showDisbandConfirm = false
    @State private var copyCount = 0

    private var info: TeamBasicInfo { team.current.info }
    private var theme: SongGameTheme { SongGameTheme(currentMode: user.currentMode) }
    private var nameDaysLeft: Int { TeamLock.daysLeft(until: info.nameUnlockDate, now: .now) }
    private var courseDaysLeft: Int { TeamLock.daysLeft(until: info.courseUnlockDate, now: .now) }
    private var pendingCount: Int { team.current.pendingMembers.count }

    var body: some View {
        List {
            profileSection
            promotableSection
            courseSection
            memberSection
            codeSection
            disbandSection
        }
        .settingsListStyle()
        .teamDebugID("team.manage")
        .navigationTitle("团队管理")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: TeamManageRoute.self) { route in
            switch route {
            case .course: TeamCourseSettingPage(team: team, user: user)
            case .members: TeamMemberManagePage(team: team, user: user, popToHome: popToHome)
            case .pending: TeamPendingPage(team: team, user: user)
            }
        }
        .sheet(item: $editing) { field in
            TeamProfileEditSheet(field: field, team: team, user: user)
        }
        .onAppear { promotable = info.promotable }
        .onChange(of: info.promotable) { _, value in promotable = value }
        .onChange(of: promotable) { _, value in
            guard value != info.promotable else { return }
            updatePromotable(value)
        }
        .sensoryFeedback(.success, trigger: copyCount)
        .alert("暂时不能修改名称", isPresented: $showNameLocked) {
            Button("好", role: .cancel) {}
        } message: {
            Text(info.nameUnlockDate.map { TeamManageLogic.nameLockMessage(unlock: $0, timeZone: .current) } ?? "")
        }
        .alert("重新生成团队代码？", isPresented: $showRotateConfirm) {
            Button("取消", role: .cancel) {}
            Button("重新生成", action: rotateCode)
        } message: {
            Text("旧代码会立即失效，已有成员不受影响。")
        }
        .alert("解散「\(info.displayName)」？", isPresented: $showDisbandConfirm) {
            Button("取消", role: .cancel) {}
            Button("解散", role: .destructive, action: disband)
        } message: {
            Text("\(team.current.members.count) 名成员将被移出，留言、动态与组曲记录会全部删除，且无法恢复。")
        }
    }

    // MARK: Sections

    private var profileSection: some View {
        Section {
            valueRow("名称", info.displayName, trailingSymbol: nameDaysLeft > 0 ? "lock.fill" : "chevron.right") {
                if nameDaysLeft > 0 { showNameLocked = true } else { editing = .name }
            }
            valueRow("方针", info.style, trailingSymbol: "chevron.right") { editing = .style }
            Button { editing = .remarks } label: {
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("介绍").foregroundStyle(.primary)
                        Text(info.remarks.isEmpty ? "未填写" : info.remarks)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .padding(.top, 4)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        } header: {
            Text("团队资料")
        } footer: {
            if nameDaysLeft > 0, let unlock = info.nameUnlockDate {
                Text("名称 \(TeamManageLogic.dayText(unlock, timeZone: .current))后可再次修改。")
            }
        }
    }

    private var promotableSection: some View {
        Section {
            Toggle("出现在推荐列表", isOn: $promotable)
                .tint(theme.primaryColor(for: colorScheme))
        } footer: {
            Text("关闭后，只能通过团队代码找到团队。")
        }
    }

    private var courseSection: some View {
        Section {
            NavigationLink(value: TeamManageRoute.course) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("组曲挑战")
                        if !info.courseName.isEmpty {
                            Text(courseDaysLeft > 0
                                 ? "\(info.courseUnlockDate.map { TeamManageLogic.dayText($0, timeZone: .current) } ?? "")后可修改"
                                 : "现在可以修改")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 8)
                    Text(info.courseName.isEmpty ? "未设置" : info.courseName)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
    }

    private var memberSection: some View {
        Section {
            NavigationLink(value: TeamManageRoute.members) {
                LabeledContent("成员管理") {
                    Text("\(team.current.members.count)/\(TeamManageLogic.maxMembers)").monospacedDigit()
                }
            }
            NavigationLink(value: TeamManageRoute.pending) {
                LabeledContent("加入申请") {
                    if pendingCount > 0 {
                        Text("\(pendingCount)")
                            .font(.footnote.weight(.bold).monospacedDigit())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .frame(minWidth: 22, minHeight: 22)
                            .background(Color(.systemRed), in: .capsule)
                            .accessibilityLabel("\(pendingCount) 条待处理")
                    } else {
                        Text("无")
                    }
                }
            }
        }
    }

    private var codeSection: some View {
        Section("团队代码") {
            HStack {
                Text(info.teamCode)
                    .font(.system(.title3, design: .monospaced).weight(.semibold))
                    .textSelection(.enabled)
                Spacer()
                Button("复制", systemImage: "doc.on.doc", action: copyCode)
                    .font(.footnote.weight(.semibold))
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .controlSize(.small)
                    .tint(theme.primaryColor(for: colorScheme))
            }
            Button("重新生成团队代码…") { showRotateConfirm = true }
                .tint(theme.primaryColor(for: colorScheme))
        }
    }

    private var disbandSection: some View {
        Section {
            Button("解散团队…", role: .destructive) { showDisbandConfirm = true }
        }
    }

    private func valueRow(_ title: String, _ value: String, trailingSymbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title).foregroundStyle(.primary)
                Spacer(minLength: 8)
                Text(value.isEmpty ? "未填写" : value)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Image(systemName: trailingSymbol)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    // MARK: Actions

    private func copyCode() {
        UIPasteboard.general.string = info.teamCode
        copyCount += 1
        TeamToast.success("已复制团队代码", info.teamCode)
    }

    private func updatePromotable(_ value: Bool) {
        let token = user.jwtToken, game = user.currentMode, teamId = info.id
        Task {
            let ok = await CFQTeamServer.adminUpdateTeamPromotable(
                authToken: token, game: game, teamId: teamId, promotable: value)
            if ok {
                TeamToast.success(value ? "已出现在推荐列表" : "已从推荐列表隐藏")
                team.refresh(user: user)
            } else {
                promotable = info.promotable
                TeamToast.failure("更新失败", "请稍后重试")
            }
        }
    }

    private func rotateCode() {
        let token = user.jwtToken, game = user.currentMode, teamId = info.id
        Task {
            let ok = await CFQTeamServer.adminRotateTeamCode(authToken: token, game: game, teamId: teamId)
            if ok {
                await team.refresh(token: token, mode: game).value
                TeamToast.success("已生成新代码", team.current.info.teamCode)
            } else {
                TeamToast.failure("生成失败", "请稍后重试")
            }
        }
    }

    private func disband() {
        let token = user.jwtToken, game = user.currentMode, teamId = info.id
        Task {
            let ok = await CFQTeamServer.adminDisbandTeam(authToken: token, game: game, teamId: teamId)
            if ok {
                TeamToast.success("团队已解散")
                team.refresh(user: user)
            } else {
                TeamToast.failure("解散失败", "请稍后重试")
            }
        }
    }
}
