//
//  ProfileComponents.swift
//  chafenqi
//
//  Shared building blocks of the redesigned player profile pages.
//

import SwiftUI
import AlertToast

// MARK: - Switching root tabs from deep pages

private struct SwitchRootTabKey: EnvironmentKey {
    static let defaultValue: (RootTab) -> Void = { _ in }
}

extension EnvironmentValues {
    /// Injected by `RootView`; lets a pushed page jump to another root tab (e.g. the empty state's "前往传分").
    var switchRootTab: (RootTab) -> Void {
        get { self[SwitchRootTabKey.self] }
        set { self[SwitchRootTabKey.self] = newValue }
    }
}

// MARK: - Remote image

/// Remote image that goes through the shared cover cache and can hand the decoded `UIImage` back
/// (needed for "save to Photos"). Pass `url == nil` for a static placeholder.
struct ProfileRemoteImage: View {
    let url: URL?
    var contentMode: ContentMode = .fill
    var loadedImage: Binding<UIImage?>?

    var body: some View {
        if let url {
            Loaded(url: url, contentMode: contentMode, loadedImage: loadedImage)
                .id(url)
        } else {
            ImageFailurePlaceholder()
        }
    }

    private struct Loaded: View {
        @StateObject private var loader: ImageLoader
        let contentMode: ContentMode
        let loadedImage: Binding<UIImage?>?

        init(url: URL, contentMode: ContentMode, loadedImage: Binding<UIImage?>?) {
            _loader = StateObject(wrappedValue: ImageLoader(url: url))
            self.contentMode = contentMode
            self.loadedImage = loadedImage
        }

        var body: some View {
            Group {
                if let image = loader.image, contentMode == .fit {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                } else {
                    Color(.tertiarySystemFill)
                        .overlay {
                            if let image = loader.image {
                                Image(uiImage: image)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                            } else if loader.failed {
                                Image(systemName: "photo")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            } else {
                                ProgressView()
                            }
                        }
                        .clipped()
                }
            }
            .onAppear {
                loader.load()
                if let image = loader.image { loadedImage?.wrappedValue = image }
            }
            .onChange(of: loader.image) { _, image in
                loadedImage?.wrappedValue = image
            }
        }
    }
}

// MARK: - Saving to Photos

/// Saves through `ImageSaver` and reports the photo library callback with the shared toast model.
@MainActor
final class ProfileImageSaver: ObservableObject {
    private var saver: ImageSaver?

    func save(_ image: UIImage?) {
        guard let image else {
            show(isSuccess: false, title: "图片尚未加载完成")
            return
        }
        let saver = ImageSaver()
        self.saver = saver
        saver.successHandler = { [weak self] in
            Task { @MainActor in self?.finish(error: nil) }
        }
        saver.errorHandler = { [weak self] error in
            Task { @MainActor in self?.finish(error: error) }
        }
        saver.writeToPhotoAlbum(image: image)
    }

    private func finish(error: Error?) {
        saver = nil
        let message = RecentPlayLogic.coverSaveMessage(error: error)
        show(isSuccess: message.isSuccess, title: message.title)
    }

    private func show(isSuccess: Bool, title: String) {
        AlertToastModel.shared.toast = AlertToast(
            displayMode: .hud,
            type: isSuccess ? .complete(.green) : .error(.red),
            title: title
        )
    }
}

// MARK: - Rarity

enum ProfileRarityStyle {
    static func color(for rarity: ProfileTrophyRarity, scheme: ColorScheme) -> Color {
        let dark = scheme == .dark
        switch rarity {
        case .rainbow: return SongRGBColor(hex: dark ? 0xC59BFF : 0x8E4BE0).swiftUIColor
        case .gold: return SongRGBColor(hex: dark ? 0xFFD147 : 0x9A5B00).swiftUIColor
        case .silver: return SongRGBColor(hex: dark ? 0xC7CDD6 : 0x5C6470).swiftUIColor
        case .bronze: return SongRGBColor(hex: dark ? 0xE09A6E : 0x9A4E24).swiftUIColor
        case .normal: return .secondary
        }
    }
}

/// Small rarity label (`虹` / `金` ...), used in lists.
struct TrophyRarityCapsule: View {
    let rarity: ProfileTrophyRarity
    let game: ProfileGame
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let color = ProfileRarityStyle.color(for: rarity, scheme: colorScheme)
        Text(rarity.displayName(for: game))
            .font(.caption2.weight(.bold))
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(color.opacity(0.14), in: Capsule())
            .overlay {
                if rarity == .rainbow {
                    Capsule().strokeBorder(Self.rainbowStroke, lineWidth: 0.8)
                }
            }
            .accessibilityLabel("稀有度 \(rarity.displayName(for: game))")
    }

    static let rainbowStroke = AngularGradient(
        colors: [.pink, .orange, .yellow, .green, .cyan, .purple, .pink],
        center: .center
    )
}

/// Current trophy on the hero card: rarity capsule + name inside a thin outlined pill.
struct ProfileTrophyPill: View {
    let trophy: ProfileHomeLogic.CurrentTrophy
    let game: ProfileGame
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let color = ProfileRarityStyle.color(for: trophy.rarity, scheme: colorScheme)
        HStack(spacing: 6) {
            TrophyRarityCapsule(rarity: trophy.rarity, game: game)
            Text(trophy.name)
                .font(.footnote.weight(.medium))
                .foregroundStyle(.primary)
                .lineLimit(1)
        }
        .padding(.leading, 4)
        .padding(.trailing, 10)
        .padding(.vertical, 3)
        .overlay {
            Capsule().strokeBorder(trophy.rarity == .normal ? Color.secondary.opacity(0.3) : color.opacity(0.45), lineWidth: 0.8)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Hero card

struct ProfileKPI {
    let label: String
    let value: String
    var subtitle: String?
}

struct ProfileMetaItem {
    let label: String
    let value: String
}

/// Name plate strip + identity row + two KPIs + meta bar (shared by I1 and I7).
struct ProfileHeroCard: View {
    let game: ProfileGame
    let nameplateURL: URL?
    @Binding var nameplateImage: UIImage?
    let avatarURL: URL?
    @Binding var avatarImage: UIImage?
    let nickname: String
    var levelChip: String?
    var trophy: ProfileHomeLogic.CurrentTrophy?
    let kpis: [ProfileKPI]
    let meta: [ProfileMetaItem]
    var onNameplateTap: () -> Void = {}
    var onAvatarTap: () -> Void = {}

    @Environment(\.colorScheme) private var colorScheme

    private var theme: SongGameTheme { game == .maimai ? .maimai : .chunithm }

    var body: some View {
        VStack(spacing: 0) {
            nameplate
                .padding([.horizontal, .top], 14)

            identityRow
                .padding(14)

            if !kpis.isEmpty {
                Divider()
                kpiStrip
            }

            if !meta.isEmpty {
                Divider()
                metaBar
            }
        }
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var nameplate: some View {
        ProfileRemoteImage(url: nameplateURL, contentMode: .fill, loadedImage: $nameplateImage)
            .aspectRatio(3.85, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5)
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: onNameplateTap)
            .accessibilityElement()
            .accessibilityLabel(game == .maimai ? "当前姓名框" : "当前名牌版")
            .accessibilityAddTraits(.isButton)
    }

    private var identityRow: some View {
        HStack(spacing: 12) {
            ProfileRemoteImage(url: avatarURL, contentMode: .fill, loadedImage: $avatarImage)
                .frame(width: 60, height: 60)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .contentShape(Rectangle())
                .onTapGesture(perform: onAvatarTap)
                .accessibilityLabel("角色头像")
                .accessibilityAddTraits(.isButton)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(nickname)
                        .font(.title3.bold())
                        .lineLimit(1)
                    if let levelChip, !levelChip.isEmpty {
                        Text(levelChip)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(theme.primaryColor(for: colorScheme))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(theme.softTintColor(for: colorScheme), in: Capsule())
                    }
                }
                if let trophy {
                    ProfileTrophyPill(trophy: trophy, game: game)
                }
            }
            Spacer(minLength: 0)
        }
    }

    private var kpiStrip: some View {
        HStack(spacing: 0) {
            ForEach(Array(kpis.enumerated()), id: \.offset) { index, kpi in
                if index > 0 { Divider() }
                VStack(spacing: 2) {
                    Text(kpi.label)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Text(kpi.value)
                        .font(.system(.title, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(kpi.subtitle ?? " ")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .accessibilityElement(children: .combine)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var metaBar: some View {
        HStack {
            ForEach(Array(meta.enumerated()), id: \.offset) { index, item in
                if index > 0 { Spacer() }
                HStack(spacing: 6) {
                    Text(item.label)
                        .foregroundStyle(.secondary)
                    Text(item.value)
                        .fontWeight(.semibold)
                        .monospacedDigit()
                }
                .font(.footnote)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
    }
}

// MARK: - Ambient background

/// About 260pt of blurred artwork (or a soft theme gradient) that melts into the grouped background.
struct ProfileAmbientBackground: View {
    let theme: SongGameTheme
    let url: URL?
    var loadedImage: Binding<UIImage?>?

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let primary = theme.primaryColor(for: colorScheme)
        ZStack {
            LinearGradient(
                colors: [primary.opacity(colorScheme == .dark ? 0.38 : 0.30), primary.opacity(0.06)],
                startPoint: .top,
                endPoint: .bottom
            )
            if let url {
                ProfileRemoteImage(url: url, contentMode: .fill, loadedImage: loadedImage)
                    .blur(radius: 30)
                    .opacity(colorScheme == .dark ? 0.45 : 0.55)
            }
        }
        .frame(height: 260)
        .clipped()
        .mask(
            LinearGradient(colors: [.black, .black.opacity(0.85), .clear], startPoint: .top, endPoint: .bottom)
        )
        .ignoresSafeArea(edges: .top)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Empty state

struct ProfileEmptyState: View {
    let theme: SongGameTheme
    @Environment(\.switchRootTab) private var switchRootTab
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ContentUnavailableView {
            Label("暂无玩家档案数据", systemImage: "person.crop.circle.badge.exclamationmark")
        } description: {
            Text("请先前往「传分」完成一次完整数据上传。")
        } actions: {
            Button {
                switchRootTab(.updater)
            } label: {
                Text("前往传分")
                    .foregroundStyle(theme.primaryButtonForegroundColor(for: colorScheme))
            }
            .buttonStyle(.borderedProminent)
            .tint(theme.primaryColor(for: colorScheme))
        }
    }
}

// MARK: - Row helpers

/// Thin wrapper so every profile entry row looks the same (29pt badge, subtitle, trailing count).
struct ProfileEntryLink<Destination: View>: View {
    let title: LocalizedStringKey
    var subtitle: String?
    let systemName: String
    let color: Color
    var trailing: String?
    @ViewBuilder let destination: () -> Destination

    var body: some View {
        NavigationLink {
            destination()
        } label: {
            SettingsRowLabel(title: title, subtitle: subtitle, systemName: systemName, color: color, trailing: trailing)
        }
    }
}

/// Rounded "LV 42" style chip.
struct ProfileLevelChip: View {
    let text: String
    let theme: SongGameTheme
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Text(text)
            .font(.caption.weight(.bold))
            .foregroundStyle(theme.primaryColor(for: colorScheme))
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(theme.softTintColor(for: colorScheme), in: Capsule())
    }
}
