//
//  PlayerMaimaiInfoView.swift
//  chafenqi
//
//  Created by xinyue on 2023/6/7.
//

import SwiftUI

struct PlayerMaimaiInfoView: View {
    @ObservedObject var user: CFQNUser

    @State private var frameImage: ProfileLoadedImage?
    @State private var nameplateImage: ProfileLoadedImage?
    @State private var captainImage: ProfileLoadedImage?
    @State private var preview: ProfilePreviewItem?
    @StateObject private var saver = ProfileImageSaver()
    @Environment(\.colorScheme) private var colorScheme

    private let theme = SongGameTheme.maimai

    private var extra: UserMaimaiExtra { user.maimai.extra }
    private var info: UserMaimaiPlayerInfoEntry? { user.maimai.info.last }
    private var currentFrame: UserMaimaiFrameEntry? { ProfileLookup.currentFrame(extra.frames) }
    private var currentPlate: UserMaimaiNameplateEntry? { ProfileLookup.currentNameplate(extra.nameplates) }
    private var resolvedCaptain: (party: [UserMaimaiCharacterEntry], captain: ProfileLookup.ResolvedMaimaiCaptain) {
        ProfileLookup.resolveMaimaiCaptain(characters: extra.characters, captainURL: info?.charUrl ?? "")
    }
    private var currentFrameURL: URL? { currentFrame.flatMap { URL(string: $0.url) } }
    private var currentNameplateURL: URL? { currentPlate.flatMap { URL(string: $0.url) } }
    private var currentCaptainURL: URL? { resolvedCaptain.captain.avatarURL }
    private var availability: ProfileAvailability {
        ProfileHomeLogic.maimaiAvailability(
            info: info,
            best: user.maimai.best,
            custom: user.maimai.custom,
            extra: extra
        )
    }

    var body: some View {
        Group {
            if !user.isPremium {
                NotPremiumView()
            } else if availability.hasAny {
                content
            } else {
                ProfileEmptyState(theme: theme)
            }
        }
        .navigationTitle("玩家档案")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            if ProfileHomeLogic.shouldShowProfileContent(isPremium: user.isPremium, availability: availability) {
                ToolbarItem(placement: .topBarTrailing) { saveMenu }
            }
        }
        .onChange(of: currentFrameURL) { _, newURL in
            frameImage = ProfileLoadedImage.reconciled(frameImage, for: newURL)
        }
        .onChange(of: currentNameplateURL) { _, newURL in
            nameplateImage = ProfileLoadedImage.reconciled(nameplateImage, for: newURL)
        }
        .onChange(of: currentCaptainURL) { _, newURL in
            captainImage = ProfileLoadedImage.reconciled(captainImage, for: newURL)
        }
    }

    // MARK: Content

    private var content: some View {
        let currentFrame = self.currentFrame
        let currentPlate = self.currentPlate
        let resolved = self.resolvedCaptain
        let party = resolved.party
        let captain = resolved.captain
        let counts = (rank: user.maimai.custom.rankCounter, status: user.maimai.custom.statusCounter)
        let catalogTotal = user.maimai.custom.catalogChartCount > 0
            ? user.maimai.custom.catalogChartCount
            : ProfileDistribution.maimaiTotalCharts(songs: user.data.maimai.songlist)
        let showStats = ProfileHomeLogic.shouldShowClearAndDistribution(availability: availability, catalogTotal: catalogTotal)

        var kpis: [ProfileKPI] = []
        if let info {
            kpis.append(
                ProfileKPI(
                    label: "Rating",
                    value: ProfileFormat.grouped(info.rating),
                    subtitle: ProfileHomeLogic.maimaiMaxRatingSubtitle(info.maxRating)
                )
            )
        }
        if showStats {
            kpis.append(
                ProfileKPI(
                    label: "总游玩谱面数",
                    value: ProfileFormat.grouped(counts.rank.reduce(0, +)),
                    subtitle: ProfileHomeLogic.catalogSubtitle(total: catalogTotal)
                )
            )
        }

        let meta: [ProfileMetaItem] = info.map {
            [
                ProfileMetaItem(label: "游玩次数", value: ProfileFormat.grouped($0.playCount)),
                ProfileMetaItem(label: "总星数", value: ProfileFormat.grouped($0.stars)),
            ]
        } ?? []

        return List {
            Section {
                ProfileHeroCard(
                    game: .maimai,
                    nameplateURL: currentPlate.flatMap { URL(string: $0.url) },
                    nameplateImage: $nameplateImage,
                    avatarURL: captain.avatarURL,
                    avatarImage: $captainImage,
                    nickname: user.maimai.nickname.isEmpty ? (info?.nickname ?? "") : user.maimai.nickname,
                    trophy: ProfileHomeLogic.maimaiCurrentTrophy(infoName: info?.trophy ?? "", trophies: extra.trophies),
                    kpis: kpis,
                    meta: meta,
                    onNameplateTap: currentPlate.flatMap { plate in
                        guard let url = URL(string: plate.url) else { return nil }
                        return {
                            preview = ProfilePreviewItem(title: plate.name, subtitle: plate.area, url: url)
                        }
                    },
                    onAvatarTap: captain.avatarURL.map { url in
                        {
                            preview = ProfilePreviewItem(
                                title: captain.previewTitle,
                                subtitle: captain.previewSubtitle,
                                url: url
                            )
                        }
                    }
                )
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            if !extra.characters.isEmpty {
                loadoutSection(party: party, captainIndex: captain.confirmedIndex)
            }

            if showStats || availability.hasCollections {
                Section {
                    if showStats {
                        ProfileEntryLink(
                            title: "歌曲完成度",
                            systemName: "chart.pie.fill",
                            color: SettingsBadgeColor.pink
                        ) {
                            ProfileClearListView(game: .maimai, user: user)
                        }
                    }
                    if availability.hasCollections {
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
                            subtitle: ProfileHomeLogic.captainSubtitle(
                                name: captain.member?.name,
                                level: captain.member?.level
                            ),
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
                    }
                } header: {
                    Text("收藏品与统计")
                }
            }

            if showStats {
                ProfileDistributionSection(
                    game: .maimai,
                    rankCounts: counts.rank,
                    statusCounts: counts.status,
                    totalCharts: catalogTotal
                )
            }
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

    private func loadoutSection(party: [UserMaimaiCharacterEntry], captainIndex: Int?) -> some View {
        Section {
            if party.isEmpty {
                Text("暂无编队信息")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                let partyItems = ProfileMaimaiPartnerLogic.items(party)
                let captainID = captainIndex.flatMap { partyItems.indices.contains($0) ? partyItems[$0].id : nil }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: 5), spacing: 8) {
                    ForEach(partyItems) { item in
                        loadoutSlot(item.member, isCaptain: item.id == captainID)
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
        let validFrame = frameImage?.image(matching: currentFrameURL)
        let validNameplate = nameplateImage?.image(matching: currentNameplateURL)
        let validCaptain = captainImage?.image(matching: currentCaptainURL)

        return Menu {
            Button {
                saver.save(frameImage, expectedURL: currentFrameURL)
            } label: {
                Label("保存当前背景板", systemImage: "rectangle.stack")
            }
            .disabled(validFrame == nil || saver.isSaving)
            Button {
                saver.save(nameplateImage, expectedURL: currentNameplateURL)
            } label: {
                Label("保存当前姓名框", systemImage: "photo.on.rectangle.angled")
            }
            .disabled(validNameplate == nil || saver.isSaving)
            Button {
                saver.save(captainImage, expectedURL: currentCaptainURL)
            } label: {
                Label("保存队长立绘", systemImage: "person.crop.square")
            }
            .disabled(validCaptain == nil || saver.isSaving)
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .accessibilityLabel("更多操作")
    }
}
