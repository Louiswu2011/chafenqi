//
//  PlayerInfoView.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/5/9.
//

import SwiftUI

struct PlayerChunithmInfoView: View {
    @ObservedObject var user: CFQNUser

    @State private var nameplateImage: ProfileLoadedImage?
    @State private var avatarImage: ProfileLoadedImage?
    @State private var preview: ProfilePreviewItem?
    @State private var copyTick = 0
    @StateObject private var saver = ProfileImageSaver()
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let theme = SongGameTheme.chunithm

    private var extra: UserChunithmExtra { user.chunithm.extra }
    private var info: UserChunithmPlayerInfo? { user.chunithm.info.last }
    private var currentPlate: UserChunithmNameplateEntry? { extra.nameplates.first(where: \.current) }
    private var currentNameplateURL: URL? { currentPlate.flatMap { URL(string: $0.url) } }
    private var currentAvatarURL: URL? { info.flatMap { URL(string: ProfileHomeLogic.chunithmAvatarURL($0.charUrl)) } }
    private var availability: ProfileAvailability {
        ProfileHomeLogic.chunithmAvailability(
            info: info,
            best: user.chunithm.best,
            custom: user.chunithm.custom,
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
        .onChange(of: currentNameplateURL) { _, newURL in
            nameplateImage = ProfileLoadedImage.reconciled(nameplateImage, for: newURL)
        }
        .onChange(of: currentAvatarURL) { _, newURL in
            avatarImage = ProfileLoadedImage.reconciled(avatarImage, for: newURL)
        }
    }

    // MARK: Content

    private var content: some View {
        let currentPlate = self.currentPlate
        let currentSkill = extra.skills.first(where: \.current)
        let currentIcon = extra.mapIcons.first(where: \.current)
        let trophyName = info?.trophy ?? ""
        let counts = (rank: user.chunithm.custom.rankCounter, status: user.chunithm.custom.statusCounter)
        let playedCount = counts.rank.reduce(0, +)
        let catalogTotal = user.chunithm.custom.catalogChartCount > 0
            ? user.chunithm.custom.catalogChartCount
            : ProfileDistribution.chunithmTotalCharts(songs: user.data.chunithm.musics)
        let showStats = ProfileHomeLogic.shouldShowClearAndDistribution(availability: availability, catalogTotal: catalogTotal)
        let tickets = ProfileHomeLogic.ticketRowTexts(extra.tickets)
        let friendCode = info?.friendCode ?? ""
        let charLevel = ProfileChunithmListLogic.characterLevelText(rank: info?.charRank ?? "")
        let avatarURL = currentAvatarURL

        let kpis: [ProfileKPI]
        let meta: [ProfileMetaItem]
        if let info {
            let overpower = ProfileHomeLogic.overpowerText(raw: info.rawOverpower, percent: info.percentOverpower)
            kpis = [
                ProfileKPI(
                    label: "Rating",
                    value: ProfileHomeLogic.chunithmRatingText(info.rating),
                    subtitle: ProfileHomeLogic.chunithmMaxRatingSubtitle(info.maxRating)
                ),
                ProfileKPI(label: "OVERPOWER", value: overpower.value, subtitle: overpower.percent),
            ]
            meta = [
                ProfileMetaItem(label: "游玩次数", value: ProfileFormat.grouped(info.playCount)),
                ProfileMetaItem(label: "总游玩谱面数", value: ProfileFormat.grouped(playedCount)),
            ]
        } else {
            kpis = showStats
                ? [
                    ProfileKPI(
                        label: "总游玩谱面数",
                        value: ProfileFormat.grouped(playedCount),
                        subtitle: ProfileHomeLogic.catalogSubtitle(total: catalogTotal)
                    )
                ]
                : []
            meta = []
        }

        return List {
            Section {
                ProfileHeroCard(
                    game: .chunithm,
                    nameplateURL: currentPlate.flatMap { URL(string: $0.url) },
                    nameplateImage: $nameplateImage,
                    avatarURL: avatarURL,
                    avatarImage: $avatarImage,
                    nickname: user.chunithm.nickname.isEmpty ? (info?.nickname ?? "") : user.chunithm.nickname,
                    levelChip: ProfileHomeLogic.levelText(info?.level ?? ""),
                    trophy: ProfileHomeLogic.chunithmCurrentTrophy(name: trophyName, trophies: extra.trophies),
                    kpis: kpis,
                    meta: meta,
                    onNameplateTap: currentPlate.flatMap { plate in
                        guard let url = URL(string: plate.url) else { return nil }
                        return {
                            preview = ProfilePreviewItem(title: plate.name, subtitle: "名牌版", url: url)
                        }
                    },
                    onAvatarTap: avatarURL.map { url in
                        {
                            let title = (info?.charName.isEmpty == false) ? info!.charName : "当前角色"
                            preview = ProfilePreviewItem(
                                title: title,
                                subtitle: charLevel.isEmpty ? nil : charLevel,
                                url: url
                            )
                        }
                    }
                )
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            if showStats {
                ProfileDistributionSection(
                    game: .chunithm,
                    rankCounts: counts.rank,
                    statusCounts: counts.status,
                    totalCharts: catalogTotal
                )
            }

            let hasCharacterInfo = info.map {
                !$0.charName.trimmingCharacters(in: .whitespaces).isEmpty || !charLevel.isEmpty
            } ?? false
            if hasCharacterInfo || currentSkill != nil {
                Section {
                    if let info, hasCharacterInfo {
                        characterRow(
                            info: info,
                            level: charLevel,
                            avatarString: ProfileHomeLogic.chunithmAvatarURL(info.charUrl)
                        )
                    }
                    if let currentSkill {
                        skillRow(currentSkill)
                    }
                } header: {
                    Text("当前配置")
                }
            }

            if let info {
                Section {
                    coinsRow(info: info)

                    if ProfileMisc.showsStatues(
                        ghost: info.ghostStatue, silver: info.silverStatue, gold: info.goldStatue, rainbow: info.rainbowStatue
                    ) {
                        HStack(alignment: .top, spacing: 12) {
                            SettingsIconBadge(systemName: "trophy.fill", color: SettingsBadgeColor.indigo)
                            VStack(alignment: .leading, spacing: 6) {
                                Text("企鹅像")
                                RecentFlowLayout(spacing: 6, lineSpacing: 6) {
                                    statueChip("幽灵", count: info.ghostStatue, rarity: .normal)
                                    statueChip("银", count: info.silverStatue, rarity: .silver)
                                    statueChip("金", count: info.goldStatue, rarity: .gold)
                                    statueChip("虹", count: info.rainbowStatue, rarity: .rainbow)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.vertical, 2)
                        .accessibilityElement(children: .combine)
                    }
                } header: {
                    Text("背包")
                }
            }

            if !friendCode.isEmpty {
                Section {
                    friendCodeRow(friendCode)
                }
            }

            if showStats || availability.hasCollections {
                Section {
                    if showStats {
                        ProfileEntryLink(
                            title: "歌曲完成度",
                            systemName: "chart.pie.fill",
                            color: SettingsBadgeColor.pink
                        ) {
                            ProfileClearListView(game: .chunithm, user: user)
                        }
                    }
                    if availability.hasCollections {
                        ProfileEntryLink(
                            title: "角色",
                            subtitle: ProfileHomeLogic.chunithmCurrentCharacterSubtitle(name: info?.charName, rank: info?.charRank),
                            systemName: "person.2.fill",
                            color: SettingsBadgeColor.red,
                            trailing: "\(extra.characters.count)"
                        ) {
                            ProfileChunithmCharacterListView(characters: extra.characters)
                        }
                        ProfileEntryLink(
                            title: "技能",
                            subtitle: currentSkill.flatMap { ProfileHomeLogic.currentSubtitle("\($0.name) · Lv.\($0.level)") },
                            systemName: "bolt.fill",
                            color: SettingsBadgeColor.purple,
                            trailing: "\(extra.skills.count)"
                        ) {
                            ProfileChunithmSkillListView(skills: extra.skills)
                        }
                        ProfileEntryLink(
                            title: "名牌版",
                            subtitle: ProfileHomeLogic.currentSubtitle(currentPlate?.name),
                            systemName: "photo.on.rectangle.angled",
                            color: SettingsBadgeColor.orange,
                            trailing: "\(extra.nameplates.count)"
                        ) {
                            ProfileGalleryView(chunithmNameplates: extra.nameplates)
                        }
                        ProfileEntryLink(
                            title: "称号",
                            subtitle: ProfileHomeLogic.currentSubtitle(trophyName),
                            systemName: "checkmark.seal.fill",
                            color: SettingsBadgeColor.amber,
                            trailing: "\(extra.trophies.count)"
                        ) {
                            ProfileTrophyListView(chunithm: extra.trophies, currentName: trophyName)
                        }
                        ProfileEntryLink(
                            title: "功能票",
                            subtitle: tickets.subtitle,
                            systemName: "ticket.fill",
                            color: SettingsBadgeColor.green,
                            trailing: tickets.trailing
                        ) {
                            ProfileChunithmTicketListView(tickets: extra.tickets)
                        }
                        ProfileEntryLink(
                            title: "地图头像",
                            subtitle: ProfileHomeLogic.currentSubtitle(currentIcon?.name),
                            systemName: "mappin.and.ellipse",
                            color: SettingsBadgeColor.teal,
                            trailing: "\(extra.mapIcons.count)"
                        ) {
                            ProfileMapIconGridView(mapIcons: extra.mapIcons)
                        }
                    }
                } header: {
                    Text("收藏品与统计")
                }
            }
        }
        .settingsListStyle()
        .scrollContentBackground(.hidden)
        .profileReadableWidth()
        .background(alignment: .top) {
            ProfileAmbientBackground(theme: theme, url: currentPlate.flatMap { URL(string: $0.url) })
        }
        .background(Color(.systemGroupedBackground))
        .sensoryFeedback(.success, trigger: copyTick)
        .sheet(item: $preview) { item in
            ProfileImagePreviewSheet(item: item, theme: theme)
        }
    }

    // MARK: Rows

    @ViewBuilder
    private func coinsRow(info: UserChunithmPlayerInfo) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            HStack(alignment: .top, spacing: 12) {
                SettingsIconBadge(systemName: "dollarsign.circle.fill", color: SettingsBadgeColor.amber)
                VStack(alignment: .leading, spacing: 4) {
                    Text("金币")
                    Text(ProfileFormat.grouped(info.currentGold))
                        .font(.body.weight(.bold))
                        .monospacedDigit()
                    Text("累计获得 \(ProfileFormat.grouped(info.totalGold))")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 2)
            .accessibilityElement(children: .combine)
        } else {
            HStack(spacing: 12) {
                SettingsIconBadge(systemName: "dollarsign.circle.fill", color: SettingsBadgeColor.amber)
                VStack(alignment: .leading, spacing: 2) {
                    Text("金币")
                    Text("累计获得 \(ProfileFormat.grouped(info.totalGold))")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Text(ProfileFormat.grouped(info.currentGold))
                    .font(.body.weight(.bold))
                    .monospacedDigit()
            }
            .padding(.vertical, 2)
            .accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder
    private func friendCodeRow(_ friendCode: String) -> some View {
        let copyButton = Button {
            copyFriendCode(friendCode)
        } label: {
            Text("复制")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(theme.primaryButtonForegroundColor(for: colorScheme))
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .frame(minHeight: 32)
                .background(theme.primaryColor(for: colorScheme), in: Capsule())
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)

        if dynamicTypeSize.isAccessibilitySize {
            HStack(alignment: .top, spacing: 12) {
                SettingsIconBadge(systemName: "person.text.rectangle.fill", color: SettingsBadgeColor.teal)
                VStack(alignment: .leading, spacing: 6) {
                    Text("好友代码")
                    Text(ProfileMisc.formatFriendCode(friendCode))
                        .font(.system(.footnote, design: .monospaced))
                        .foregroundStyle(.secondary)
                    copyButton
                }
            }
            .padding(.vertical, 2)
        } else {
            HStack(spacing: 12) {
                SettingsIconBadge(systemName: "person.text.rectangle.fill", color: SettingsBadgeColor.teal)
                VStack(alignment: .leading, spacing: 2) {
                    Text("好友代码")
                    Text(ProfileMisc.formatFriendCode(friendCode))
                        .font(.system(.footnote, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                copyButton
            }
            .padding(.vertical, 2)
        }
    }

    private func characterRow(info: UserChunithmPlayerInfo, level: String, avatarString: String) -> some View {
        let exp = ProfileMisc.clampedExp(info.charExp)
        let title = info.charName.isEmpty ? "当前角色" : info.charName
        return HStack(alignment: dynamicTypeSize.isAccessibilitySize ? .top : .center, spacing: 12) {
            ProfileRemoteImage(url: URL(string: avatarString), contentMode: .fill)
                .frame(width: 52, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 6) {
                if dynamicTypeSize.isAccessibilitySize {
                    Text(title)
                        .fontWeight(.semibold)
                        .fixedSize(horizontal: false, vertical: true)
                    if !level.isEmpty {
                        ProfileLevelChip(text: level, theme: theme)
                    }
                } else {
                    HStack {
                        Text(title)
                            .fontWeight(.semibold)
                            .lineLimit(1)
                        Spacer(minLength: 8)
                        if !level.isEmpty {
                            ProfileLevelChip(text: level, theme: theme)
                                .fixedSize()
                        }
                    }
                }
                ProgressView(value: exp)
                    .tint(theme.primaryColor(for: colorScheme))
                Text(ProfileHomeLogic.expProgressText(exp))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    private func skillRow(_ skill: UserChunithmSkillEntry) -> some View {
        HStack(alignment: dynamicTypeSize.isAccessibilitySize ? .top : .center, spacing: 12) {
            ProfileRemoteImage(url: URL(string: skill.url), contentMode: .fill)
                .frame(width: 46, height: 46)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 6) {
                if dynamicTypeSize.isAccessibilitySize {
                    Text(skill.name)
                        .fontWeight(.semibold)
                        .fixedSize(horizontal: false, vertical: true)
                    ProfileLevelChip(text: "Lv.\(skill.level)", theme: theme)
                } else {
                    HStack {
                        Text(skill.name)
                            .fontWeight(.semibold)
                            .lineLimit(1)
                        Spacer(minLength: 8)
                        ProfileLevelChip(text: "Lv.\(skill.level)", theme: theme)
                            .fixedSize()
                    }
                }
                Text(skill.description)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    private func statueChip(_ name: String, count: Int, rarity: ProfileTrophyRarity) -> some View {
        let color = ProfileRarityStyle.color(for: rarity, scheme: colorScheme)
        return HStack(spacing: 4) {
            Text(name)
            Text("\(count)")
                .fontWeight(.bold)
                .monospacedDigit()
        }
        .font(.caption)
        .foregroundStyle(color)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(color.opacity(0.14), in: Capsule())
    }

    // MARK: Actions

    private func copyFriendCode(_ code: String) {
        UIPasteboard.general.string = code
        copyTick += 1
        ProfileToast.showCopied("已复制好友代码")
    }

    private var saveMenu: some View {
        let validAvatar = avatarImage?.image(matching: currentAvatarURL)
        let validNameplate = nameplateImage?.image(matching: currentNameplateURL)

        return Menu {
            Button {
                saver.save(avatarImage, expectedURL: currentAvatarURL)
            } label: {
                Label("保存当前角色图", systemImage: "person.crop.square")
            }
            .disabled(validAvatar == nil || saver.isSaving)
            Button {
                saver.save(nameplateImage, expectedURL: currentNameplateURL)
            } label: {
                Label("保存当前名牌版", systemImage: "photo.on.rectangle.angled")
            }
            .disabled(validNameplate == nil || saver.isSaving)
            if let code = info?.friendCode, !code.isEmpty {
                Button {
                    copyFriendCode(code)
                } label: {
                    Label("复制好友代码", systemImage: "person.text.rectangle")
                }
            }
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .accessibilityLabel("更多操作")
    }
}

struct PlayerInfoView_Previews: PreviewProvider {
    static var previews: some View {
        PlayerChunithmInfoView(user: CFQNUser())
    }
}
