//
//  PlayerMaimaiInfoView.swift
//  chafenqi
//
//  Created by xinyue on 2023/6/7.
//

import SwiftUI

let maiRankHex = [
    Color(hex: 0xf4d941),
    Color(hex: 0xf6ca3a),
    Color(hex: 0xf6bc35),
    Color(hex: 0xf5ad33),
    Color(hex: 0xf39f32),
    Color(hex: 0xf09033),
    Color(hex: 0xec8235),
    Color(hex: 0xBF682A)
]
let maiRankDesc = ["SSS+", "SSS", "SS+", "SS", "S+", "S", "其他"]

struct PlayerMaimaiInfoView: View {
    @ObservedObject var user: CFQNUser

    @State private var frameImage: UIImage?
    @State private var nameplateImage: UIImage?
    @State private var captainImage: UIImage?
    @State private var preview: ProfilePreviewItem?
    @StateObject private var saver = ProfileImageSaver()
    @Environment(\.colorScheme) private var colorScheme

    private let theme = SongGameTheme.maimai

    private var extra: UserMaimaiExtra { user.maimai.extra }
    private var info: UserMaimaiPlayerInfoEntry? { user.maimai.info.last }
    private var hasData: Bool { user.isPremium && !ProfileHomeLogic.isMaimaiExtraEmpty(extra) }

    var body: some View {
        Group {
            if hasData {
                content
            } else {
                ProfileEmptyState(theme: theme)
            }
        }
        .navigationTitle("玩家档案")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            if hasData {
                ToolbarItem(placement: .topBarTrailing) { saveMenu }
            }
        }
    }

    // MARK: Content

    private var content: some View {
        let currentFrame = ProfileLookup.currentFrame(extra.frames)
        let currentPlate = ProfileLookup.currentNameplate(extra.nameplates)
        let infoCharURL = info?.charUrl ?? ""
        let party = ProfileLookup.party(characters: extra.characters, captainURL: infoCharURL)
        let captain = party.first
        let counts = (rank: user.maimai.custom.rankCounter, status: user.maimai.custom.statusCounter)
        let catalogTotal = ProfileDistribution.maimaiTotalCharts(songs: user.data.maimai.songlist)

        return List {
            Section {
                ProfileHeroCard(
                    game: .maimai,
                    nameplateURL: currentPlate.flatMap { URL(string: $0.url) },
                    nameplateImage: $nameplateImage,
                    avatarURL: URL(string: infoCharURL.isEmpty ? (captain?.url ?? "") : infoCharURL),
                    avatarImage: $captainImage,
                    nickname: user.maimai.nickname.isEmpty ? (info?.nickname ?? "") : user.maimai.nickname,
                    trophy: ProfileHomeLogic.maimaiCurrentTrophy(infoName: info?.trophy ?? "", trophies: extra.trophies),
                    kpis: [
                        ProfileKPI(
                            label: "Rating",
                            value: ProfileFormat.grouped(info?.rating ?? 0),
                            subtitle: ProfileHomeLogic.maimaiMaxRatingSubtitle(info?.maxRating ?? 0)
                        ),
                        ProfileKPI(
                            label: "总游玩谱面数",
                            value: ProfileFormat.grouped(counts.rank.reduce(0, +)),
                            subtitle: ProfileHomeLogic.catalogSubtitle(total: catalogTotal)
                        ),
                    ],
                    meta: [
                        ProfileMetaItem(label: "游玩次数", value: ProfileFormat.grouped(info?.playCount ?? 0)),
                        ProfileMetaItem(label: "总星数", value: ProfileFormat.grouped(info?.stars ?? 0)),
                    ],
                    onNameplateTap: {
                        guard let currentPlate else { return }
                        preview = ProfilePreviewItem(title: currentPlate.name, subtitle: currentPlate.area, url: URL(string: currentPlate.url))
                    },
                    onAvatarTap: {
                        guard let captain else { return }
                        preview = previewItem(for: captain)
                    }
                )
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            if !extra.characters.isEmpty {
                loadoutSection(party: party)
            }

            Section {
                ProfileEntryLink(
                    title: "歌曲完成度",
                    systemName: "chart.pie.fill",
                    color: SettingsBadgeColor.pink
                ) {
                    InfoMaimaiClearList(user: user)
                }
                ProfileEntryLink(
                    title: "称号",
                    subtitle: ProfileHomeLogic.currentSubtitle(
                        ProfileHomeLogic.maimaiCurrentTrophy(infoName: info?.trophy ?? "", trophies: extra.trophies)?.name
                    ),
                    systemName: "checkmark.seal.fill",
                    color: SettingsBadgeColor.amber,
                    trailing: "\(extra.trophies.count)"
                ) {
                    ProfileTrophyListView(maimai: extra.trophies)
                }
                ProfileEntryLink(
                    title: "旅行伙伴",
                    subtitle: ProfileHomeLogic.captainSubtitle(name: captain?.name, level: captain?.level),
                    systemName: "person.2.fill",
                    color: SettingsBadgeColor.red,
                    trailing: "\(extra.characters.count)"
                ) {
                    ProfileMaimaiPartnerListView(characters: extra.characters)
                }
                ProfileEntryLink(
                    title: "姓名框",
                    subtitle: ProfileHomeLogic.currentSubtitle(currentPlate?.name),
                    systemName: "photo.on.rectangle.angled",
                    color: SettingsBadgeColor.orange,
                    trailing: "\(extra.nameplates.count)"
                ) {
                    ProfileGalleryView(maimaiNameplates: extra.nameplates)
                }
                ProfileEntryLink(
                    title: "背景板",
                    subtitle: ProfileHomeLogic.currentSubtitle(currentFrame?.name),
                    systemName: "rectangle.stack.fill",
                    color: SettingsBadgeColor.maimai,
                    trailing: "\(extra.frames.count)"
                ) {
                    ProfileGalleryView(maimaiFrames: extra.frames)
                }
            } header: {
                Text("收藏品与统计")
            }

            ProfileDistributionSection(
                game: .maimai,
                rankCounts: counts.rank,
                statusCounts: counts.status,
                totalCharts: catalogTotal
            )
        }
        .settingsListStyle()
        .scrollContentBackground(.hidden)
        .background(alignment: .top) {
            ProfileAmbientBackground(
                theme: theme,
                url: currentFrame.flatMap { URL(string: $0.url) },
                loadedImage: $frameImage
            )
        }
        .background(Color(.systemGroupedBackground))
        .sheet(item: $preview) { item in
            ProfileImagePreviewSheet(item: item, theme: theme)
        }
    }

    // MARK: Loadout

    private func loadoutSection(party: [UserMaimaiCharacterEntry]) -> some View {
        Section {
            if party.isEmpty {
                Text("暂无编队信息")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: 5), spacing: 8) {
                    ForEach(Array(party.enumerated()), id: \.offset) { index, member in
                        loadoutSlot(member, isCaptain: index == 0)
                    }
                }
                .padding(.vertical, 4)
            }
        } header: {
            HStack {
                Text("当前旅行伙伴")
                Spacer()
                NavigationLink {
                    ProfileMaimaiPartnerListView(characters: extra.characters)
                } label: {
                    HStack(spacing: 2) {
                        Text("查看全部")
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                    }
                    .font(.subheadline)
                    .foregroundStyle(theme.primaryColor(for: colorScheme))
                    .frame(minHeight: 44)
                }
            }
            .textCase(nil)
        }
    }

    private func loadoutSlot(_ member: UserMaimaiCharacterEntry, isCaptain: Bool) -> some View {
        Button {
            preview = previewItem(for: member)
        } label: {
            VStack(spacing: 4) {
                ProfileRemoteImage(url: URL(string: member.url), contentMode: .fill)
                    .aspectRatio(1, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay {
                        if isCaptain {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(theme.primaryColor(for: colorScheme), lineWidth: 2)
                        }
                    }
                    .overlay(alignment: .bottom) {
                        if isCaptain {
                            Text("队长")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(theme.primaryButtonForegroundColor(for: colorScheme))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1)
                                .background(theme.primaryColor(for: colorScheme), in: Capsule())
                                .offset(y: 4)
                        }
                    }
                Text(ProfileHomeLogic.levelText(member.level))
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("\(isCaptain ? "队长 " : "")\(member.name) \(ProfileHomeLogic.levelText(member.level))")
    }

    private func previewItem(for member: UserMaimaiCharacterEntry) -> ProfilePreviewItem {
        let level = ProfileHomeLogic.levelText(member.level)
        let subtitle = [member.area, level].filter { !$0.isEmpty }.joined(separator: " · ")
        return ProfilePreviewItem(title: member.name, subtitle: subtitle, url: URL(string: member.url))
    }

    // MARK: Menu

    private var saveMenu: some View {
        Menu {
            Button {
                saver.save(frameImage)
            } label: {
                Label("保存当前背景板", systemImage: "rectangle.stack")
            }
            .disabled(frameImage == nil)
            Button {
                saver.save(nameplateImage)
            } label: {
                Label("保存当前姓名框", systemImage: "photo.on.rectangle.angled")
            }
            .disabled(nameplateImage == nil)
            Button {
                saver.save(captainImage)
            } label: {
                Label("保存队长立绘", systemImage: "person.crop.square")
            }
            .disabled(captainImage == nil)
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .accessibilityLabel("更多操作")
    }
}

extension Color {
    init(hex: UInt, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xff) / 255,
            green: Double((hex >> 08) & 0xff) / 255,
            blue: Double((hex >> 00) & 0xff) / 255,
            opacity: alpha
        )
    }
}
