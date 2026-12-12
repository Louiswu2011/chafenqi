//
//  TeamCourseTab.swift
//  chafenqi
//
//  T8 course challenge: course card (always expanded), team ranking with medals, tap a row for the
//  per-track scores, and the empty state. The "mine" dock is drawn by the page from `standing`.
//

import SwiftUI

struct TeamCourseTab: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let team: TeamInfo
    /// Already ranked (`CFQTeam.currentSnapshot.courseRanking`), so the tab never sorts.
    let ranking: [TeamCourseRecord]
    let user: CFQNUser
    let theme: SongGameTheme
    let isLeader: Bool
    /// Bounds the user's own row is measured against; the row reports only whether it is fully inside.
    let visibleBounds: TeamViewport?
    @Binding var mineFullyVisible: Bool
    let onSetupCourse: () -> Void

    @State private var expandedUserId: Int?
    /// Catalog lookups for the three tracks, rebuilt only when `trackKey` changes.
    @State private var trackItems: [TrackItem]

    init(
        team: TeamInfo, ranking: [TeamCourseRecord], user: CFQNUser, theme: SongGameTheme, isLeader: Bool,
        visibleBounds: TeamViewport?, mineFullyVisible: Binding<Bool>,
        onSetupCourse: @escaping () -> Void
    ) {
        self.team = team
        self.ranking = ranking
        self.user = user
        self.theme = theme
        self.isLeader = isLeader
        self.visibleBounds = visibleBounds
        self._mineFullyVisible = mineFullyVisible
        self.onSetupCourse = onSetupCourse
        self._trackItems = State(initialValue: Self.buildTracks(info: team.info, user: user))
    }

    /// What the track lookups depend on: the stored tracks, the game and the size of the catalog.
    private struct TrackKey: Equatable {
        let tracks: [String]
        let mode: Int
        let catalogCount: Int
    }

    private var trackKey: TrackKey {
        TrackKey(
            tracks: [info.courseTrack1, info.courseTrack2, info.courseTrack3], mode: mode,
            catalogCount: mode == 0 ? user.data.chunithm.musics.count : user.data.maimai.songlist.count)
    }

    private var info: TeamBasicInfo { team.info }
    private var mode: Int { user.currentMode }

    var body: some View {
        if info.courseName.isEmpty {
            emptyState
        } else {
            let ranking = self.ranking
            VStack(alignment: .leading, spacing: 0) {
                courseCard(ranking)
                HStack(alignment: .firstTextBaseline) {
                    Text("队内排行").font(.title3.weight(.bold)).accessibilityAddTraits(.isHeader)
                    Spacer()
                    Text(mode == 1 ? "合计达成率" : "合计分数").font(.footnote).foregroundStyle(.secondary)
                }
                .padding(.horizontal, 16)
                .padding(.top, 22)
                .padding(.bottom, 7)
                rankingList(ranking)
            }
            .onChange(of: trackKey) { trackItems = Self.buildTracks(info: info, user: user) }
        }
    }

    // MARK: Empty

    private var emptyState: some View {
        ContentUnavailableView {
            Label(isLeader ? "还没有设置组曲" : "队长还没有设置组曲", systemImage: "list.bullet.rectangle")
        } description: {
            Text(isLeader
                 ? "挑选 3 张谱面组成组曲，成员在 1 PC 内按顺序游玩并传分，即可参加队内排行。"
                 : "设置后，在 1 PC 内按顺序游玩 3 张指定谱面并传分，即可参加队内排行。")
        } actions: {
            if isLeader {
                Button("设置组曲", action: onSetupCourse)
                    .buttonStyle(.borderedProminent)
                    .tint(theme.primaryColor(for: colorScheme))
            }
        }
        .padding(.top, 24)
    }

    // MARK: Course card

    private func courseCard(_ ranking: [TeamCourseRecord]) -> some View {
        let pass = TeamCourseLogic.passRate(ranking)
        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                Text(info.courseName).font(.title3.weight(.bold))
                HStack(spacing: 6) {
                    TeamChip(
                        text: "生命值 \(TeamCourseLogic.healthText(info.courseHealth))",
                        tone: .tint(theme), systemImage: "heart.fill")
                    TeamChip(text: TeamCourseLogic.penaltyLabels(mode: mode, info: info).joined(separator: " · "))
                }
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            Divider()
            ForEach(Array(trackItems.enumerated()), id: \.offset) { index, track in
                if index > 0 { TeamRowDivider(inset: 98) }
                trackRow(index: index, track: track)
            }
            Divider()
            VStack(spacing: 8) {
                HStack {
                    Text("通过 \(pass.passed) / 挑战 \(pass.challenged)")
                    Spacer()
                    Text("通过率 \(Int((pass.ratio * 100).rounded()))%").foregroundStyle(.secondary)
                }
                .font(.footnote)
                .monospacedDigit()
                TeamMeter(progress: pass.ratio, color: theme.primaryColor(for: colorScheme))
            }
            .padding(16)
            .accessibilityElement(children: .combine)
        }
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(.rect(cornerRadius: 20, style: .continuous))
    }

    private func trackRow(index: Int, track: TrackItem) -> some View {
        HStack(spacing: 12) {
            Text("\(index + 1)")
                .font(.subheadline.weight(.bold).monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 18)
            SongCoverView(coverURL: track.coverURL, size: 52, cornerRadius: 8, withShadow: false)
            VStack(alignment: .leading, spacing: 2) {
                Text(track.title).font(.callout.weight(.semibold)).lineLimit(1)
                Text(track.artist).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let option = track.option {
                SongDifficultyPill(option: option, theme: theme, showConstant: false)
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 68)
        .accessibilityElement(children: .combine)
    }

    // MARK: Ranking

    @ViewBuilder
    private func rankingList(_ ranking: [TeamCourseRecord]) -> some View {
        if ranking.isEmpty {
            TeamGroupedCard {
                ContentUnavailableView("还没有人完成挑战", systemImage: "flag", description: Text("成为第一个挑战组曲的成员吧。"))
                    .padding(.vertical, 12)
            }
        } else {
            TeamGroupedCard {
                ForEach(Array(ranking.enumerated()), id: \.element.userId) { index, record in
                    if index > 0 { TeamRowDivider(inset: 100) }
                    recordRow(rank: index + 1, record: record)
                }
            }
        }
    }

    @ViewBuilder
    private func recordRow(rank: Int, record: TeamCourseRecord) -> some View {
        let member = team.members.first { $0.userId == record.userId }
        let isMine = record.userId == user.userId
        let open = expandedUserId == record.userId
        let button = Button {
            withAnimation(reduceMotion ? nil : .snappy) {
                expandedUserId = open ? nil : record.userId
            }
        } label: {
            HStack(spacing: 12) {
                LeaderboardRankBadge(rank: rank, isSelf: isMine, theme: theme)
                    .frame(width: 44, alignment: .leading)
                avatar(member, userId: record.userId)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(member?.nickname.transformingHalfwidthFullwidth() ?? TeamActivityLogic.departedAuthorName)
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(member == nil ? .secondary : .primary)
                            .lineLimit(1)
                        if isMine { TeamRoleTag(kind: .me, theme: theme) }
                    }
                    Text(TeamHomeLogic.dayTimeText(timestamp: record.timestamp, now: .now, timeZone: .current))
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: 1) {
                    Text(record.totalScore(mode: mode)).font(.callout.weight(.bold).monospacedDigit())
                    Text(record.cleared ? "通过" : "未通过")
                        .font(.caption)
                        .foregroundStyle(record.cleared ? Color(.systemGreen) : Color(.systemOrange))
                }
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 60)
            .background(isMine ? theme.primaryColor(for: colorScheme).opacity(0.07) : Color.clear)
        }
        .buttonStyle(TeamRowButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityHint(open ? "收起各曲成绩" : "展开各曲成绩")
        VStack(spacing: 0) {
            if isMine {
                button.teamMineRowVisibility(
                    bounds: visibleBounds, fullyVisible: $mineFullyVisible)
            } else {
                button
            }
            if open { recordDetail(record) }
        }
        .id(record.userId)
    }

    private func avatar(_ member: TeamMember?, userId: Int) -> some View {
        Group {
            if let member {
                TeamAvatarView(member: member, size: 36)
            } else {
                TeamAvatarView(urlString: "", nickname: "", userId: userId, size: 36, departed: true)
            }
        }
    }

    private func recordDetail(_ record: TeamCourseRecord) -> some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(record.trackRecords.prefix(3).enumerated()), id: \.offset) { index, track in
                let done = (Double(track.score.replacingOccurrences(of: "%", with: "")) ?? 0) > 0
                VStack(spacing: 2) {
                    Text("TRACK \(index + 1)").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                    Text(done ? scoreText(track.score) : "—").font(.subheadline.weight(.bold).monospacedDigit())
                    Text(done ? (track.damage > 0 ? "−\(track.damage) 生命" : "无扣血") : "未完成")
                        .font(.caption)
                        .foregroundStyle(track.damage > 0 && done ? Color(.systemOrange) : Color.secondary)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 8)
        .background(Color(.tertiarySystemFill).opacity(0.5))
        .transition(.opacity)
    }

    private func scoreText(_ score: String) -> String {
        mode == 1 && !score.hasSuffix("%") ? score + "%" : score
    }

    // MARK: Tracks

    private struct TrackItem {
        let title: String
        let artist: String
        let coverURL: URL?
        let option: SongDifficultyOption?
    }

    private static func buildTracks(info: TeamBasicInfo, user: CFQNUser) -> [TrackItem] {
        let mode = user.currentMode
        return (info.courseTracks() ?? []).map { track in
            if mode == 0 {
                guard let music = user.data.chunithm.musics.first(where: { $0.musicID == track.musicId }) else {
                    return TrackItem(title: "曲目 #\(track.musicId)", artist: "", coverURL: nil, option: nil)
                }
                return TrackItem(
                    title: music.title, artist: music.artist, coverURL: music.coverURL,
                    option: SongDifficultyOption.chunithmOptions(for: music).first { $0.levelIndex == track.levelIndex })
            }
            guard let song = user.data.maimai.songlist.first(where: { $0.musicId == track.musicId }) else {
                return TrackItem(title: "曲目 #\(track.musicId)", artist: "", coverURL: nil, option: nil)
            }
            return TrackItem(
                title: song.title, artist: song.basicInfo.artist, coverURL: song.coverURL,
                option: SongDifficultyOption.maimaiOptions(for: song).first { $0.levelIndex == track.levelIndex })
        }
    }
}

/// Floating "my result" bar of the course ranking, in the style of `TeamLeaderboardDock`.
/// Only shown for a ranked user, so there is no "not challenged" state here.
struct TeamCourseDock: View {
    let standing: TeamCourseLogic.Standing
    let records: [TeamCourseRecord]
    let userId: Int
    let mode: Int
    let theme: SongGameTheme
    let onTap: () -> Void

    var body: some View {
        if case let .ranked(rank, gap) = standing {
            let mine = records.first { $0.userId == userId }
            Button(action: onTap) {
                HStack(spacing: 10) {
                    LeaderboardRankBadge(rank: rank, isSelf: true, theme: theme)
                        .frame(width: 44, alignment: .leading)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("我的成绩")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        if let gap {
                            Text("距上一名 \(TeamCourseLogic.gapText(gap, mode: mode))")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        } else {
                            Text("队内第一").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .trailing, spacing: 2) {
                        Text(mine?.totalScore(mode: mode) ?? "—")
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .foregroundStyle(.primary)
                        Text(mine?.cleared == true ? "通过" : "未通过")
                            .font(.caption)
                            .foregroundStyle(mine?.cleared == true ? Color(.systemGreen) : Color(.systemOrange))
                    }
                    .fixedSize()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 13)
                .modifier(LeaderboardFloatingCardStyle(theme: theme))
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("轻点定位到组曲排行中的我的成绩")
            .modifier(LeaderboardPinnedBarChrome())
            .accessibilityShowsLargeContentViewer()
            // A floating bar must not eat the screen: cap its text at the largest standard size.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
    }
}
