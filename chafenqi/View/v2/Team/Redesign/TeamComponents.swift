//
//  TeamComponents.swift
//  chafenqi
//
//  Small building blocks shared by the redesigned team screens.
//

import SwiftUI
import AlertToast

extension View {
    /// Accessibility identifier for UI automation, Debug builds only.
    @ViewBuilder
    func teamDebugID(_ id: String) -> some View {
        #if DEBUG
        accessibilityIdentifier(id)
        #else
        self
        #endif
    }
}

extension View {
    /// Centers the content in a column of at most `TeamLayoutLogic.columnMaxWidth` (iPad, regular width);
    /// compact widths are unaffected. A frame does not turn a lazy stack into an eager one.
    func teamContentColumn() -> some View {
        frame(maxWidth: TeamLayoutLogic.columnMaxWidth)
            .frame(maxWidth: .infinity)
    }
}

extension View {
    /// Bar material that runs edge to edge (the scroll view or screen clips it) while the content
    /// stays in its column; like `.background(.bar)` it extends under the safe areas.
    func teamBarBackground() -> some View {
        background { Rectangle().fill(.bar).frame(width: 4000).ignoresSafeArea() }
    }

    /// Like a navigation bar's scroll edge: transparent (the page background shows through) until the view
    /// is pinned, then the bar material fades in with a hairline at the bottom. The animation lives on the
    /// background only, so it never touches the scroll view's own layout.
    func teamPinnedBarBackground(pinned: Bool) -> some View {
        modifier(TeamPinnedBarBackground(pinned: pinned))
    }
}

private struct TeamPinnedBarBackground: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let pinned: Bool

    func body(content: Content) -> some View {
        content
            .background {
                ZStack(alignment: .bottom) {
                    Rectangle().fill(.bar).frame(width: 4000).ignoresSafeArea()
                    Divider().frame(width: 4000)
                }
                .opacity(pinned ? 1 : 0)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: pinned)
            }
    }
}

/// Inset-grouped style container (12pt radius) for rows that are not part of a `List`.
struct TeamGroupedCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(.rect(cornerRadius: 12, style: .continuous))
    }
}

/// Where a row sits in a grouped card made of separate rows: decides which corners are rounded
/// and whether a divider is drawn above it.
struct TeamGroupedRowPosition: Equatable {
    let index: Int
    let count: Int

    var roundsTop: Bool { index == 0 }
    var roundsBottom: Bool { index == count - 1 }
    var hasDivider: Bool { index > 0 }
}

extension View {
    /// One row of a grouped card for use directly inside a `LazyVStack`: draws its own slice of the
    /// card (background, rounded outer corners, divider above) and the 16pt page margin.
    func teamGroupedRow(index: Int, count: Int, dividerInset: CGFloat = 16) -> some View {
        modifier(TeamGroupedRowModifier(position: .init(index: index, count: count), dividerInset: dividerInset))
    }
}

private struct TeamGroupedRowModifier: ViewModifier {
    let position: TeamGroupedRowPosition
    let dividerInset: CGFloat

    func body(content: Content) -> some View {
        VStack(spacing: 0) {
            if position.hasDivider { TeamRowDivider(inset: dividerInset) }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color(.secondarySystemGroupedBackground),
            in: UnevenRoundedRectangle(
                topLeadingRadius: position.roundsTop ? 12 : 0, bottomLeadingRadius: position.roundsBottom ? 12 : 0,
                bottomTrailingRadius: position.roundsBottom ? 12 : 0, topTrailingRadius: position.roundsTop ? 12 : 0,
                style: .continuous))
        .padding(.horizontal, 16)
    }
}

struct TeamRowDivider: View {
    var inset: CGFloat = 16

    var body: some View {
        Divider().padding(.leading, inset)
    }
}

/// Plain row button that highlights while pressed, like a list cell.
struct TeamRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(.rect)
            .background(configuration.isPressed ? Color(.tertiarySystemFill) : Color.clear)
    }
}

/// Section caption above a `TeamGroupedCard`. `strong` is the 20pt bold list heading.
struct TeamSectionTitle: View {
    let text: String
    var strong = false

    var body: some View {
        Text(text)
            .font(strong ? .title3.weight(.bold) : .footnote)
            .foregroundStyle(strong ? Color.primary : Color.secondary)
            .padding(.horizontal, 16)
            .padding(.top, 22)
            .padding(.bottom, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

struct TeamChip: View {
    enum Tone {
        case neutral
        case tint(SongGameTheme)
        case green
    }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let text: String
    var tone: Tone = .neutral
    var systemImage: String?
    var compact = false

    var body: some View {
        HStack(spacing: 3) {
            if let systemImage {
                Image(systemName: systemImage).imageScale(.small)
            }
            Text(text).lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
        }
        .font((compact ? Font.caption2 : Font.caption).weight(.semibold).monospacedDigit())
        .foregroundStyle(foreground)
        .padding(.horizontal, compact ? 7 : 9)
        .frame(minHeight: compact ? 20 : 24)
        .background(background, in: .capsule)
    }

    private var foreground: Color {
        switch tone {
        case .neutral: .secondary
        case .tint(let theme): theme.primaryColor(for: colorScheme)
        case .green: Color(.systemGreen)
        }
    }

    private var background: Color {
        switch tone {
        case .neutral: Color(.tertiarySystemFill)
        case .tint(let theme): theme.softTintColor(for: colorScheme)
        case .green: Color(.systemGreen).opacity(0.14)
        }
    }
}

/// Generic team mark (teams have no avatar): a rounded square with the `person.3.fill` symbol.
struct TeamGlyphBadge: View {
    @Environment(\.colorScheme) private var colorScheme

    let theme: SongGameTheme
    var size: CGFloat = 72

    var body: some View {
        Image(systemName: "person.3.fill")
            .font(.system(size: size * 0.4, weight: .semibold))
            .foregroundStyle(theme.primaryButtonForegroundColor(for: colorScheme))
            .frame(width: size, height: size)
            .background(
                theme.primaryColor(for: colorScheme),
                in: .rect(cornerRadius: size * 0.25, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// Full-width 50pt primary button in the game accent colour.
struct TeamPrimaryButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled

    let theme: SongGameTheme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(isEnabled ? theme.primaryButtonForegroundColor(for: colorScheme) : Color(.tertiaryLabel))
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(
                isEnabled ? theme.primaryColor(for: colorScheme) : Color(.quaternarySystemFill),
                in: .rect(cornerRadius: 14, style: .continuous))
            .opacity(configuration.isPressed ? 0.82 : 1)
    }
}

struct TeamCharCounter: View {
    let count: Int
    let limit: Int

    var body: some View {
        Text("\(count)/\(limit)")
            .font(.footnote.monospacedDigit())
            .foregroundStyle(count > limit ? Color.red : Color(.tertiaryLabel))
            .fontWeight(count > limit ? .semibold : .regular)
            .accessibilityLabel("已输入 \(count) 字，上限 \(limit) 字")
    }
}

extension String {
    var teamTrimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

/// HUD toasts shared by the team screens.
@MainActor
enum TeamToast {
    static func success(_ title: String, _ subtitle: String? = nil) {
        AlertToastModel.shared.toast = AlertToast(
            displayMode: .hud, type: .complete(.green), title: title, subTitle: subtitle)
    }

    static func failure(_ title: String, _ subtitle: String? = nil) {
        AlertToastModel.shared.toast = AlertToast(
            displayMode: .hud, type: .error(.red), title: title, subTitle: subtitle)
    }
}
