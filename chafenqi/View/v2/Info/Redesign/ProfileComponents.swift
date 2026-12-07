//
//  ProfileComponents.swift
//  chafenqi
//
//  Shared building blocks of the redesigned player profile pages.
//

import SwiftUI
import Observation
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

// MARK: - Transparent edge trimming

/// Official nameplate artwork carries transparent margins (soft shadow, rounded corners) that show up as gaps
/// when the image is scaled to fill a card. These helpers find the visible area and crop to it.
enum ProfileImageTrim {
    /// Pixels at or below this alpha count as empty (shadows are faint, the artwork itself is opaque).
    static let defaultAlphaThreshold: UInt8 = 128
    /// Refuse to crop below this fraction of either side, so a mostly transparent image never collapses.
    static let minimumKeptFraction: CGFloat = 0.6

    /// Smallest pixel rectangle (top-left origin) containing every pixel above `alphaThreshold`; `nil` if there is none.
    static func opaqueBounds(of image: CGImage, alphaThreshold: UInt8 = defaultAlphaThreshold) -> CGRect? {
        let width = image.width, height = image.height
        guard width > 0, height > 0 else { return nil }
        var data = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = data.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }

        func visible(_ x: Int, _ y: Int) -> Bool { data[(y * width + x) * 4 + 3] > alphaThreshold }
        func rowHasContent(_ y: Int) -> Bool { (0..<width).contains { visible($0, y) } }
        func columnHasContent(_ x: Int, _ rows: ClosedRange<Int>) -> Bool { rows.contains { visible(x, $0) } }

        guard let top = (0..<height).first(where: rowHasContent),
              let bottom = (0..<height).reversed().first(where: rowHasContent),
              let left = (0..<width).first(where: { columnHasContent($0, top...bottom) }),
              let right = (0..<width).reversed().first(where: { columnHasContent($0, top...bottom) })
        else { return nil }
        return CGRect(x: left, y: top, width: right - left + 1, height: bottom - top + 1)
    }

    /// `image` cropped to its visible area, or `image` itself when there is nothing to crop or the crop would be extreme.
    static func trimmed(_ image: UIImage, alphaThreshold: UInt8 = defaultAlphaThreshold) -> UIImage {
        guard let cg = image.cgImage,
              let bounds = opaqueBounds(of: cg, alphaThreshold: alphaThreshold) else { return image }
        let full = CGRect(x: 0, y: 0, width: cg.width, height: cg.height)
        guard bounds != full,
              bounds.width >= CGFloat(cg.width) * minimumKeptFraction,
              bounds.height >= CGFloat(cg.height) * minimumKeptFraction,
              let cropped = cg.cropping(to: bounds) else { return image }
        return UIImage(cgImage: cropped, scale: image.scale, orientation: image.imageOrientation)
    }
}

// MARK: - Remote image

struct ProfileLoadedImage: Equatable {
    let url: URL
    let image: UIImage

    func image(matching currentURL: URL?) -> UIImage? {
        guard let currentURL, url == currentURL else { return nil }
        return image
    }

    static func reconciled(_ current: ProfileLoadedImage?, for expectedURL: URL?) -> ProfileLoadedImage? {
        guard let current, let expectedURL, current.url == expectedURL else { return nil }
        return current
    }
}

enum ProfileRemoteImagePhase: Equatable {
    case empty
    case loading
    case failed
    case loaded
}

/// Remote image that goes through the shared cover cache and binds the decoded image to its exact URL
/// (needed for "save to Photos"). Pass `url == nil` for a static placeholder.
struct ProfileRemoteImage: View {
    let url: URL?
    var contentMode: ContentMode = .fill
    /// Only used with `.fit`: shape of the placeholder until the image is loaded (then the image's own ratio is used).
    var placeholderAspectRatio: CGFloat? = nil
    /// Only used with `.fit`: crop transparent margins before display (nameplates).
    var trimsTransparentEdges = false
    var maxPixelSize: Int? = nil
    var loadedImage: Binding<ProfileLoadedImage?>?
    var retryID: Int = 0
    var phase: Binding<ProfileRemoteImagePhase>?

    private struct LoadedKey: Hashable {
        let url: URL
        let maxPixelSize: Int?
        let retryID: Int
    }

    var body: some View {
        Group {
            if let url {
                Loaded(
                    url: url,
                    contentMode: contentMode,
                    placeholderAspectRatio: placeholderAspectRatio,
                    trimsTransparentEdges: trimsTransparentEdges,
                    maxPixelSize: maxPixelSize,
                    loadedImage: loadedImage,
                    phase: phase
                )
                .id(LoadedKey(url: url, maxPixelSize: maxPixelSize, retryID: retryID))
            } else {
                Group {
                    if let placeholderAspectRatio {
                        ImageFailurePlaceholder().aspectRatio(placeholderAspectRatio, contentMode: .fit)
                    } else {
                        ImageFailurePlaceholder()
                    }
                }
                .onAppear {
                        loadedImage?.wrappedValue = nil
                        phase?.wrappedValue = .empty
                    }
            }
        }
        .onChange(of: url) { _, newURL in
            loadedImage?.wrappedValue = ProfileLoadedImage.reconciled(loadedImage?.wrappedValue, for: newURL)
            if newURL == nil {
                phase?.wrappedValue = .empty
            }
        }
    }

    private struct Loaded: View {
        @StateObject private var loader: ImageLoader
        let url: URL
        let contentMode: ContentMode
        let placeholderAspectRatio: CGFloat?
        let trimsTransparentEdges: Bool
        @State private var trimmedImage: UIImage?
        let loadedImage: Binding<ProfileLoadedImage?>?
        let phase: Binding<ProfileRemoteImagePhase>?

        init(
            url: URL,
            contentMode: ContentMode,
            placeholderAspectRatio: CGFloat?,
            trimsTransparentEdges: Bool,
            maxPixelSize: Int?,
            loadedImage: Binding<ProfileLoadedImage?>?,
            phase: Binding<ProfileRemoteImagePhase>?
        ) {
            _loader = StateObject(wrappedValue: ImageLoader(url: url, maxPixelSize: maxPixelSize))
            self.url = url
            self.contentMode = contentMode
            self.placeholderAspectRatio = placeholderAspectRatio
            self.trimsTransparentEdges = trimsTransparentEdges
            self.loadedImage = loadedImage
            self.phase = phase
        }

        var body: some View {
            Group {
                if let image = loader.image, contentMode == .fit {
                    Image(uiImage: trimsTransparentEdges ? (trimmedImage ?? image) : image)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                } else {
                    placeholderBase
                        .overlay {
                            if let image = loader.image {
                                Image(uiImage: image)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                            } else if loader.failed {
                                Image(systemName: "exclamationmark.triangle")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                    .accessibilityLabel("图片加载失败")
                            } else {
                                ProgressView()
                            }
                        }
                        .clipped()
                }
            }
            .onAppear {
                loader.load()
                updateTrimmedImage()
                syncState()
            }
            .onChange(of: loader.image) { _, _ in
                updateTrimmedImage()
                syncState()
            }
            .onChange(of: loader.failed) { _, _ in
                syncState()
            }
        }

        @ViewBuilder
        private var placeholderBase: some View {
            if contentMode == .fit, let ratio = placeholderAspectRatio {
                Color(.tertiarySystemFill).aspectRatio(ratio, contentMode: .fit)
            } else {
                Color(.tertiarySystemFill)
            }
        }

        private func updateTrimmedImage() {
            guard trimsTransparentEdges, let image = loader.image else {
                trimmedImage = nil
                return
            }
            trimmedImage = ProfileImageTrim.trimmed(image)
        }

        private func syncState() {
            guard loadedImage != nil || phase != nil else { return }
            if let image = loader.image {
                loadedImage?.wrappedValue = ProfileLoadedImage(url: url, image: image)
                phase?.wrappedValue = .loaded
            } else if loader.failed {
                if loadedImage?.wrappedValue?.url == url {
                    loadedImage?.wrappedValue = nil
                }
                phase?.wrappedValue = .failed
            } else {
                if loadedImage?.wrappedValue?.url != url {
                    loadedImage?.wrappedValue = nil
                }
                phase?.wrappedValue = .loading
            }
        }
    }
}

// MARK: - Saving to Photos

struct ProfileToastEvent: Equatable, Identifiable {
    let id: UUID
    let isSuccess: Bool
    let title: String

    init(id: UUID = UUID(), isSuccess: Bool, title: String) {
        self.id = id
        self.isSuccess = isSuccess
        self.title = title
    }

    func makeAlertToast() -> AlertToast {
        AlertToast(
            displayMode: .hud,
            type: isSuccess ? .complete(.green) : .error(.red),
            title: title
        )
    }
}

/// Saves through `ImageSaver` with single-flight protection and reports feedback to a chosen sink.
@MainActor
final class ProfileImageSaver: ObservableObject {
    typealias ImageWriter = (UIImage, @escaping (Error?) -> Void) -> Void
    typealias RemoteImageLoader = @Sendable (URL) async -> UIImage?

    @Published private(set) var isSaving = false
    @Published private(set) var lastFeedback: ProfileToastEvent?

    private var activeToken: UUID?
    private let writeImage: ImageWriter
    private let loadImage: RemoteImageLoader?
    private let onFeedback: ((ProfileToastEvent) -> Void)?

    init(
        writeImage: ImageWriter? = nil,
        loadImage: RemoteImageLoader? = nil,
        onFeedback: ((ProfileToastEvent) -> Void)? = nil
    ) {
        self.writeImage = writeImage ?? { image, completion in
            let saver = ImageSaver()
            saver.successHandler = { completion(nil) }
            saver.errorHandler = { error in completion(error) }
            saver.writeToPhotoAlbum(image: image)
        }
        self.loadImage = loadImage
        self.onFeedback = onFeedback
    }

    func save(_ loaded: ProfileLoadedImage?, expectedURL: URL?) {
        save(loaded?.image(matching: expectedURL))
    }

    func save(_ image: UIImage?) {
        guard !isSaving else { return }
        guard let image else {
            emitFeedback(ProfileToastEvent(isSuccess: false, title: "图片尚未加载完成"))
            return
        }
        let token = UUID()
        activeToken = token
        isSaving = true
        beginWrite(image, token: token)
    }

    func save(url: URL?, store: CoverImageStore = .shared) {
        guard !isSaving else { return }
        guard let url else {
            emitFeedback(ProfileToastEvent(isSuccess: false, title: "暂无可保存图片"))
            return
        }
        let token = UUID()
        activeToken = token
        isSaving = true
        let loader = self.loadImage ?? { targetURL in
            await store.image(for: targetURL)
        }
        Task { [weak self] in
            let image = await loader(url)
            guard let self, self.activeToken == token else { return }
            guard let image else {
                self.activeToken = nil
                self.isSaving = false
                self.emitFeedback(ProfileToastEvent(isSuccess: false, title: "图片加载失败"))
                return
            }
            self.beginWrite(image, token: token)
        }
    }

    private func beginWrite(_ image: UIImage, token: UUID) {
        writeImage(image) { [weak self] error in
            if Thread.isMainThread {
                MainActor.assumeIsolated {
                    self?.finish(error: error, token: token)
                }
            } else {
                Task { @MainActor [weak self] in
                    self?.finish(error: error, token: token)
                }
            }
        }
    }

    private func finish(error: Error?, token: UUID) {
        guard activeToken == token else { return }
        activeToken = nil
        isSaving = false
        let message = RecentPlayLogic.coverSaveMessage(error: error)
        emitFeedback(ProfileToastEvent(isSuccess: message.isSuccess, title: message.title))
    }

    private func emitFeedback(_ event: ProfileToastEvent) {
        lastFeedback = event
        if let onFeedback {
            onFeedback(event)
        } else {
            ProfileToast.show(event)
        }
    }
}

/// Isolated preview sheet state so presenting or dismissing artwork previews does not invalidate the profile list.
@MainActor
@Observable
final class ProfilePreviewPresenter {
    var item: ProfilePreviewItem?

    func show(_ item: ProfilePreviewItem) {
        self.item = item
    }
}

struct ProfilePreviewSheetHost: View {
    @Bindable var presenter: ProfilePreviewPresenter
    let theme: SongGameTheme

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .sheet(item: $presenter.item) { item in
                ProfileImagePreviewSheet(item: item, theme: theme)
            }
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
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let color = ProfileRarityStyle.color(for: trophy.rarity, scheme: colorScheme)
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                HStack(alignment: .top, spacing: 6) {
                    TrophyRarityCapsule(rarity: trophy.rarity, game: game)
                    Text(trophy.name)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(trophy.rarity == .normal ? Color.secondary.opacity(0.3) : color.opacity(0.45), lineWidth: 0.8)
                }
            } else {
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
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Hero card

struct ProfileKPI: Equatable {
    let label: String
    let value: String
    var subtitle: String?
}

/// Name plate strip + identity row + two KPIs + meta bar (shared by I1 and I7).
struct ProfileHeroCard: View {
    let game: ProfileGame
    let nameplateURL: URL?
    let avatarURL: URL?
    let nickname: String
    var levelChip: String?
    var trophy: ProfileHomeLogic.CurrentTrophy?
    let kpis: [ProfileKPI]
    var onNameplateTap: (() -> Void)? = nil
    var onAvatarTap: (() -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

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

        }
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var nameplateContent: some View {
        ProfileRemoteImage(
            url: nameplateURL,
            contentMode: .fit,
            placeholderAspectRatio: ProfileHomeLogic.nameplatePlaceholderAspectRatio,
            trimsTransparentEdges: true
        )
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5)
        }
    }

    @ViewBuilder
    private var nameplate: some View {
        if let onNameplateTap {
            Button(action: onNameplateTap) {
                nameplateContent
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(game == .maimai ? "当前姓名框" : "当前名牌版")
            .accessibilityHint("轻点查看大图")
        } else {
            nameplateContent
        }
    }

    private var avatarContent: some View {
        ProfileRemoteImage(url: avatarURL, contentMode: .fill, maxPixelSize: 180)
            .frame(width: 60, height: 60)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    @ViewBuilder
    private var avatarView: some View {
        if let onAvatarTap {
            Button(action: onAvatarTap) {
                avatarContent
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("角色头像")
            .accessibilityHint("轻点查看大图")
        } else {
            avatarContent
        }
    }

    @ViewBuilder
    private var identityRow: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 10) {
                avatarView
                VStack(alignment: .leading, spacing: 6) {
                    Text(nickname)
                        .font(.title3.bold())
                        .fixedSize(horizontal: false, vertical: true)
                    if let levelChip, !levelChip.isEmpty {
                        ProfileLevelChip(text: levelChip, theme: theme)
                    }
                    if let trophy {
                        ProfileTrophyPill(trophy: trophy, game: game)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(spacing: 12) {
                avatarView

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(nickname)
                            .font(.title3.bold())
                            .lineLimit(1)
                        if let levelChip, !levelChip.isEmpty {
                            ProfileLevelChip(text: levelChip, theme: theme)
                                .fixedSize()
                        }
                    }
                    if let trophy {
                        ProfileTrophyPill(trophy: trophy, game: game)
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    @ViewBuilder
    private var kpiStrip: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(kpis.enumerated()), id: \.offset) { index, kpi in
                    if index > 0 { Divider() }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(kpi.label)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Text(kpi.value)
                            .font(.system(.title, design: .rounded).weight(.bold))
                            .monospacedDigit()
                            .fixedSize(horizontal: false, vertical: true)
                        if let subtitle = kpi.subtitle, !subtitle.isEmpty {
                            Text(subtitle)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .accessibilityElement(children: .combine)
                }
            }
        } else {
            HStack(spacing: 0) {
                ForEach(Array(kpis.enumerated()), id: \.offset) { index, kpi in
                    if index > 0 { Divider() }
                    VStack(spacing: 2) {
                        Text(kpi.label)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Text(kpi.value)
                            .font(.system(.title2, design: .rounded).weight(.bold))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                        Text(kpi.subtitle ?? " ")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 12)
                    .accessibilityElement(children: .combine)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Ambient background

/// About 260pt of blurred artwork (or a soft theme gradient) that melts into the grouped background.
struct ProfileAmbientBackground: View {
    let theme: SongGameTheme
    let url: URL?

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
                ProfileRemoteImage(url: url, contentMode: .fill, maxPixelSize: 240)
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
            .foregroundStyle(theme.accessibleTextColor(for: colorScheme))
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(theme.softTintColor(for: colorScheme), in: Capsule())
    }
}

// MARK: - Readable width for iPad / regular width

struct ProfileReadableWidthModifier: ViewModifier {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    var maxWidth: CGFloat = ProfileHomeLogic.readableContentMaxWidth

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: horizontalSizeClass == .regular ? maxWidth : .infinity)
            .frame(maxWidth: .infinity)
    }
}

extension View {
    func profileReadableWidth(maxWidth: CGFloat = ProfileHomeLogic.readableContentMaxWidth) -> some View {
        modifier(ProfileReadableWidthModifier(maxWidth: maxWidth))
    }
}
