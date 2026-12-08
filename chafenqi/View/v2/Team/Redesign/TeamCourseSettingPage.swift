//
//  TeamCourseSettingPage.swift
//  chafenqi
//
//  T11 course setting: name, health menu, three song slots (picker sheet) and a confirmed submit.
//  The whole form is disabled while the 7-day lock is active.
//

import SwiftUI

struct TeamCourseSettingPage: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @ObservedObject var team: CFQTeam
    @ObservedObject var user: CFQNUser

    @State private var draft: TeamCourseDraft
    @State private var songs: [Int: TeamSongPickerItem] = [:]
    @State private var songList: [TeamSongPickerItem] = []
    @State private var catalogLoading = false
    @State private var catalogFailed = false
    @State private var pickingSlot: TrackSlot?
    @State private var showConfirm = false
    @State private var isSubmitting = false

    private struct TrackSlot: Identifiable {
        let index: Int
        var id: Int { index }
    }

    init(team: CFQTeam, user: CFQNUser) {
        self.team = team
        self.user = user
        _draft = State(initialValue: TeamCourseDraft(info: team.current.info))
    }

    private var info: TeamBasicInfo { team.current.info }
    private var theme: SongGameTheme { SongGameTheme(currentMode: user.currentMode) }
    private var daysLeft: Int { TeamLock.daysLeft(until: info.courseUnlockDate, now: .now) }
    private var locked: Bool { daysLeft > 0 }
    private var original: TeamCourseDraft { TeamCourseDraft(info: info) }
    private var canSubmit: Bool { draft.canSubmit(original: original, locked: locked) && !isSubmitting }

    var body: some View {
        List {
            if locked, let unlock = info.courseUnlockDate {
                Section {
                    HStack(alignment: .top, spacing: 12) {
                        SettingsIconBadge(systemName: "lock.fill", color: SettingsBadgeColor.slate)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(TeamManageLogic.courseLockTitle(daysLeft: daysLeft))
                                .font(.callout.weight(.semibold))
                            Text(TeamManageLogic.courseLockSubtitle(
                                lastModifiedAt: info.courseLastModifiedAt, unlock: unlock, timeZone: .current))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }

            Section("基本信息") {
                HStack(spacing: 12) {
                    Text("名称")
                    TextField("例如：星海巡礼", text: $draft.name)
                        .multilineTextAlignment(.trailing)
                        .submitLabel(.done)
                }
                Picker("生命值", selection: $draft.health) {
                    ForEach(TeamManageLogic.healthOptions, id: \.self) { health in
                        Text(TeamCourseLogic.healthText(health)).tag(health)
                    }
                }
                .pickerStyle(.menu)
            }
            .disabled(locked)

            Section("谱面（按游玩顺序）") {
                ForEach(0..<3, id: \.self) { index in
                    trackRow(index)
                }
            }
            .disabled(locked)

            if !locked && !draft.isComplete {
                Section {} footer: {
                    Text("填写名称并选满 3 张谱面后即可发布")
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .settingsListStyle()
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("组曲设置")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            Button(draft.submitTitle) { showConfirm = true }
                .buttonStyle(TeamPrimaryButtonStyle(theme: theme))
                .disabled(!canSubmit)
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 8)
                .background(.bar)
        }
        .task {
            refreshSongList()
            if songList.isEmpty { await loadCatalog(force: false) }
        }
        // The catalog object is replaced when a download finishes; follow it.
        .onChange(of: catalogSignature) { refreshSongList() }
        .sheet(item: $pickingSlot) { slot in
            TeamSongPickerSheet(
                items: songList, catalogState: catalogState,
                onRetry: { Task { await loadCatalog(force: true) } },
                theme: theme, slot: slot.index, track: $draft.tracks[slot.index])
        }
        .alert(draft.isFirstSetup ? "发布组曲？" : "应用组曲更改？", isPresented: $showConfirm) {
            Button("取消", role: .cancel) {}
            Button(draft.isFirstSetup ? "发布" : "应用", action: submit)
        } message: {
            Text("当前队内排行会被清空，且 7 天内不能再次修改组曲。")
        }
    }

    // MARK: Song catalog

    private var catalogSignature: [Int] {
        [user.currentMode, user.data.chunithm.musics.count, user.data.maimai.songlist.count]
    }

    private var catalogState: TeamSongCatalogState {
        .derive(itemCount: songList.count, isLoading: catalogLoading, failed: catalogFailed)
    }

    private func refreshSongList() {
        let items = TeamSongPickerItem.items(user: user)
        songList = items
        songs = Dictionary(items.map { ($0.musicId, $0) }, uniquingKeysWith: { first, _ in first })
    }

    private func loadCatalog(force: Bool) async {
        guard !catalogLoading else { return }
        catalogLoading = true
        catalogFailed = false
        defer { catalogLoading = false }
        do {
            let data = try await (force
                ? CFQPersistentData.forceRefresh(user: user)
                : CFQPersistentData.loadFromCacheOrRefresh(user: user))
            // The page was dismissed or the load superseded while waiting: do not write shared state.
            guard !Task.isCancelled else { return }
            user.data = data
            refreshSongList()
        } catch {
            catalogFailed = true
        }
    }

    // MARK: Rows

    @ViewBuilder
    private func trackRow(_ index: Int) -> some View {
        let track = draft.tracks[index]
        let item = track.flatMap { songs[$0.musicId] }
        Button { pickingSlot = TrackSlot(index: index) } label: {
            HStack(spacing: 12) {
                Text("\(index + 1)")
                    .font(.subheadline.weight(.bold).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 18)
                if let track {
                    SongCoverView(coverURL: item?.coverURL, size: 52, cornerRadius: 8, withShadow: false)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item?.title ?? "曲目 #\(track.musicId)")
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Text(item?.artist ?? "")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if let option = item?.options.first(where: { $0.levelIndex == track.levelIndex }) {
                        SongDifficultyPill(option: option, theme: theme, showConstant: false)
                    }
                } else {
                    Image(systemName: "plus")
                        .font(.title3)
                        .foregroundStyle(theme.primaryColor(for: colorScheme))
                        .frame(width: 52, height: 52)
                        .background(Color(.tertiarySystemFill), in: .rect(cornerRadius: 8, style: .continuous))
                    Text("选择谱面")
                        .foregroundStyle(theme.primaryColor(for: colorScheme))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if !locked {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }
            .frame(minHeight: 56)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("第 \(index + 1) 首")
        .accessibilityValue(item?.title ?? "未选择")
    }

    // MARK: Submit

    private func submit() {
        guard let payload = draft.payload(), !isSubmitting else { return }
        let token = user.jwtToken, game = user.currentMode, teamId = info.id
        isSubmitting = true
        Task {
            let result = await CFQTeamServer.adminUpdateTeamCourse(
                authToken: token, game: game, teamId: teamId, newCourse: payload)
            isSubmitting = false
            if result.isEmpty {
                TeamToast.success("组曲已更新", "队内排行已重置")
                team.refresh(user: user)
                dismiss()
            } else {
                TeamToast.failure("更新组曲失败", result)
            }
        }
    }
}
