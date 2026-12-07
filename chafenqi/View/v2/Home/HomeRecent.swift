//
//  HomeRecent.swift
//  chafenqi
//
//  Recommended recent plays module (H4).
//

import SwiftUI

struct HomeRecent: View {
    @Environment(\.colorScheme) private var colorScheme

    @ObservedObject var user: CFQNUser
    var onSwitchTab: ((RootTab) -> Void)? = nil

    private var isMaimai: Bool {
        user.currentMode == 1
    }

    private var theme: SongGameTheme {
        SongGameTheme(isMaimai: isMaimai)
    }

    private var items: [HomeRecentItem] {
        if isMaimai {
            return HomeRecentCardLogic.maimaiItems(
                from: user.maimai.custom.recommended,
                songList: user.data.maimai.songlist
            )
        } else {
            return HomeRecentCardLogic.chunithmItems(
                from: user.chunithm.custom.recommended
            )
        }
    }

    var body: some View {
        let currentItems = items

        VStack(alignment: .leading, spacing: 0) {
            if currentItems.isEmpty {
                HomeSectionHeader(title: "最近动态", isMaimai: isMaimai)
                HomeRecentEmptyCard(
                    theme: theme,
                    colorScheme: colorScheme,
                    onGoToUpdater: onSwitchTab.map { callback in { callback(.updater) } }
                )
            } else {
                HomeSectionHeader(title: "最近动态", isMaimai: isMaimai) {
                    RecentListView(user: user)
                }

                VStack(spacing: 0) {
                    ForEach(Array(currentItems.enumerated()), id: \.element.id) { index, item in
                        NavigationLink {
                            destinationView(for: item)
                        } label: {
                            HomeRecentRow(item: item, theme: theme)
                        }
                        .buttonStyle(.plain)

                        if index < currentItems.count - 1 {
                            Color(.separator)
                                .frame(height: 0.5)
                                .padding(.leading, 78)
                        }
                    }
                }
                .background(
                    Color(.secondarySystemGroupedBackground),
                    in: .rect(cornerRadius: 20, style: .continuous)
                )
            }
        }
    }

    @ViewBuilder
    private func destinationView(for item: HomeRecentItem) -> some View {
        switch item.source {
        case .maimai(let entry):
            RecentDetail(user: user, maiEntry: entry)
        case .chunithm(let entry):
            RecentDetail(user: user, chuEntry: entry)
        }
    }
}

private struct HomeRecentRow: View {
    @Environment(\.colorScheme) private var colorScheme

    let item: HomeRecentItem
    let theme: SongGameTheme

    var body: some View {
        HStack(spacing: 12) {
            SongCoverView(
                coverURL: item.coverURL,
                size: 52,
                cornerRadius: 12,
                withShadow: false
            )

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 5) {
                    if item.showDuplicateDXBadge {
                        HomeDuplicateDXBadge()
                    }

                    Text(item.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                }

                HStack(spacing: 5) {
                    Text(item.difficultyShortText)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(theme.difficultySolidForegroundColor(for: item.levelIndex))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            theme.difficultyColor(for: item.levelIndex),
                            in: Capsule()
                        )
                        .fixedSize()

                    Text(item.promptText)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(promptForegroundColor)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(promptBackgroundColor, in: Capsule())
                        .lineLimit(1)
                        .fixedSize()

                    if !item.relativeTimeText.isEmpty {
                        Text(item.relativeTimeText)
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .trailing, spacing: 4) {
                Text(item.scoreText)
                    .font(.subheadline.weight(.bold).monospacedDigit())
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                if !item.gradeText.isEmpty {
                    RecentRowCompactGradeBadge(grade: item.gradeText)
                }
            }
            .fixedSize(horizontal: true, vertical: false)
        }
        .padding(.vertical, 11)
        .padding(.horizontal, 14)
        .contentShape(.rect)
    }

    private var promptForegroundColor: Color {
        switch item.promptTone {
        case .gold:
            return colorScheme == .dark
                ? Color(red: 1.0, green: 209.0 / 255.0, blue: 71.0 / 255.0)
                : Color(red: 154.0 / 255.0, green: 91.0 / 255.0, blue: 0.0)
        case .green:
            return colorScheme == .dark
                ? Color(red: 76.0 / 255.0, green: 217.0 / 255.0, blue: 138.0 / 255.0)
                : Color(red: 30.0 / 255.0, green: 158.0 / 255.0, blue: 90.0 / 255.0)
        case .tint:
            return theme.primaryColor(for: colorScheme)
        }
    }

    private var promptBackgroundColor: Color {
        switch item.promptTone {
        case .gold:
            return colorScheme == .dark
                ? Color(red: 1.0, green: 209.0 / 255.0, blue: 71.0 / 255.0).opacity(0.18)
                : Color(red: 235.0 / 255.0, green: 168.0 / 255.0, blue: 0.0).opacity(0.16)
        case .green:
            return colorScheme == .dark
                ? Color(red: 76.0 / 255.0, green: 217.0 / 255.0, blue: 138.0 / 255.0).opacity(0.20)
                : Color(red: 30.0 / 255.0, green: 158.0 / 255.0, blue: 90.0 / 255.0).opacity(0.14)
        case .tint:
            return theme.softTintColor(for: colorScheme)
        }
    }
}

private struct HomeRecentEmptyCard: View {
    let theme: SongGameTheme
    let colorScheme: ColorScheme
    let onGoToUpdater: (() -> Void)?

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "music.note.list")
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(.secondary)

            VStack(spacing: 4) {
                Text("暂无近期游玩记录")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)

                Text("完成一次微信传分后，最近高光与推荐曲目会显示在这里")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            if let onGoToUpdater {
                Button(action: onGoToUpdater) {
                    Text("前往传分")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(theme.primaryButtonForegroundColor(for: colorScheme))
                        .padding(.horizontal, 20)
                        .frame(height: 44)
                        .background(
                            theme.primaryColor(for: colorScheme),
                            in: .rect(cornerRadius: 14, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
                .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 18)
        .padding(.vertical, 22)
        .background(
            Color(.secondarySystemGroupedBackground),
            in: .rect(cornerRadius: 20, style: .continuous)
        )
    }
}

#Preview {
    NavigationStack {
        HomeRecent(user: CFQNUser())
            .padding()
            .background(Color(.systemGroupedBackground))
    }
}
