//
//  SongRedesignBadges.swift
//  chafenqi
//

import SwiftUI

// MARK: - Hero Transition Helper

struct OptionalMatchedGeometryModifier: ViewModifier {
    let id: String
    let namespace: Namespace.ID
    let properties: MatchedGeometryProperties
    let isEnabled: Bool

    func body(content: Content) -> some View {
        if isEnabled {
            content
                .matchedGeometryEffect(id: id, in: namespace, properties: properties)
                .transition(.asymmetric(
                    insertion: .identity,
                    removal: .opacity.animation(.linear(duration: 0.01))
                ))
        } else {
            content
        }
    }
}

extension View {
    func heroMatched(
        _ id: String,
        in namespace: Namespace.ID,
        properties: MatchedGeometryProperties = .frame,
        enabled: Bool
    ) -> some View {
        modifier(OptionalMatchedGeometryModifier(
            id: id,
            namespace: namespace,
            properties: properties,
            isEnabled: enabled
        ))
    }
}

// MARK: - Toolbar Circular Buttons

struct HeroToolbarCircleLabel: View {
    @Environment(\.colorScheme) private var colorScheme

    let systemName: String
    var tint: Color = .primary
    var isLoading: Bool = false

    var body: some View {
        ZStack {
            Circle()
                .fill(.ultraThinMaterial)
                .frame(width: 36, height: 36)
                .overlay(
                    Circle()
                        .strokeBorder(
                            colorScheme == .dark
                                ? Color.white.opacity(0.14)
                                : Color.black.opacity(0.08),
                            lineWidth: 0.5
                        )
                )
                .shadow(color: Color.black.opacity(0.08), radius: 4, y: 2)

            if isLoading {
                ProgressView()
                    .controlSize(.small)
            } else {
                Image(systemName: systemName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(tint)
            }
        }
        .frame(width: 44, height: 44)
        .contentShape(Rectangle())
    }
}

struct HeroToolbarCircleButton: View {
    let systemName: String
    var tint: Color = .primary
    var isLoading: Bool = false
    var bounceTrigger: Bool = false
    var accessibilityLabel: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HeroToolbarCircleLabel(
                systemName: systemName,
                tint: tint,
                isLoading: isLoading
            )
            .symbolEffect(.bounce, value: bounceTrigger)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(accessibilityLabel))
    }
}

// MARK: - Difficulty Strip

struct DifficultyStripView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let options: [SongDifficultyOption]
    @Binding var selectedLevelIndex: Int
    let theme: SongGameTheme
    let heroNamespace: Namespace.ID
    let reduceMotion: Bool

    private var usesHorizontalFallback: Bool {
        dynamicTypeSize > .xLarge
    }

    var body: some View {
        Group {
            if usesHorizontalFallback {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(options) { option in
                            chipButton(option: option, isExpanded: true)
                        }
                    }
                    .padding(.vertical, 2)
                }
            } else {
                HStack(spacing: 6) {
                    ForEach(options) { option in
                        chipButton(option: option, isExpanded: false)
                    }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: selectedLevelIndex)
    }

    @ViewBuilder
    private func chipButton(option: SongDifficultyOption, isExpanded: Bool) -> some View {
        let isSelected = option.levelIndex == selectedLevelIndex
        let baseColor = theme.difficultyColor(for: option.levelIndex)
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)

        Button {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.16)) {
                selectedLevelIndex = option.levelIndex
            }
        } label: {
            VStack(spacing: 2) {
                Text(isExpanded ? option.fullName : option.shortName)
                    .font(.system(size: isExpanded ? 12 : 10.5, weight: .bold))
                    .tracking(0.2)
                    .lineLimit(1)
                Text(option.displayValue)
                    .font(.subheadline.weight(.bold).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
            .foregroundStyle(
                isSelected
                    ? theme.difficultySolidForegroundColor(for: option.levelIndex)
                    : theme.difficultyTextColor(for: option.levelIndex, colorScheme: colorScheme)
            )
            .padding(.horizontal, isExpanded ? 14 : 4)
            .frame(minWidth: isExpanded ? 88 : nil, maxWidth: isExpanded ? nil : .infinity)
            .frame(height: 48)
            .background {
                if isSelected {
                    shape.fill(baseColor)
                } else {
                    shape
                        .fill(Color(.secondarySystemGroupedBackground).opacity(colorScheme == .dark ? 0.72 : 0.78))
                        .overlay(shape.fill(baseColor.opacity(colorScheme == .dark ? 0.22 : 0.14)))
                        .overlay(shape.strokeBorder(baseColor.opacity(0.30), lineWidth: 0.5))
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        #if DEBUG
        .accessibilityIdentifier("songDetail.diff.\(option.levelIndex)")
        #endif
    }
}

// MARK: - Compact Difficulty Pill (for Stats Header & Cards)

struct SongDifficultyPill: View {
    let option: SongDifficultyOption
    let theme: SongGameTheme
    var showConstant: Bool = true

    var body: some View {
        let baseColor = theme.difficultyColor(for: option.levelIndex)
        let fg = theme.difficultySolidForegroundColor(for: option.levelIndex)

        HStack(spacing: 5) {
            Text(option.fullName.uppercased())
                .font(.caption.weight(.bold))
                .tracking(0.3)
            if showConstant {
                Text(option.displayValue)
                    .font(.caption.weight(.bold).monospacedDigit())
            }
        }
        .foregroundStyle(fg)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Capsule().fill(baseColor))
    }
}

// MARK: - Grade, Status & Meta Badges

private enum SongGradeBadgeStyle {
    static func foregroundColor(for normalizedGrade: String, colorScheme: ColorScheme) -> Color {
        if ["SSS+", "SSS", "SS+", "SS"].contains(normalizedGrade) {
            return colorScheme == .dark
                ? SongRGBColor(hex: 0xFFD147).swiftUIColor
                : SongRGBColor(hex: 0xB87400).swiftUIColor
        } else if ["S+", "S"].contains(normalizedGrade) {
            return colorScheme == .dark
                ? SongRGBColor(hex: 0xFF9F38).swiftUIColor
                : SongRGBColor(hex: 0xC65D00).swiftUIColor
        }
        return .secondary
    }

    static func backgroundColor(for normalizedGrade: String, colorScheme: ColorScheme) -> Color {
        if ["SSS+", "SSS", "SS+", "SS"].contains(normalizedGrade) {
            return SongRGBColor(hex: 0xEBA800).swiftUIColor
                .opacity(colorScheme == .dark ? 0.24 : 0.16)
        } else if ["S+", "S"].contains(normalizedGrade) {
            return SongRGBColor(hex: 0xF58220).swiftUIColor
                .opacity(colorScheme == .dark ? 0.24 : 0.16)
        }
        return Color(.tertiarySystemFill)
    }

    static func sssPlusBorderColor(colorScheme: ColorScheme) -> Color {
        SongRGBColor(hex: colorScheme == .dark ? 0xFFD147 : 0xEBA800).swiftUIColor.opacity(0.75)
    }
}

struct SongGradeBadge: View {
    @Environment(\.colorScheme) private var colorScheme

    let grade: String

    private var normalizedGrade: String {
        grade.displayRate
    }

    var body: some View {
        Text(normalizedGrade)
            .font(.caption.weight(.bold).monospacedDigit())
            .foregroundStyle(SongGradeBadgeStyle.foregroundColor(for: normalizedGrade, colorScheme: colorScheme))
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(Capsule().fill(SongGradeBadgeStyle.backgroundColor(for: normalizedGrade, colorScheme: colorScheme)))
            .overlay {
                if normalizedGrade == "SSS+" {
                    Capsule()
                        .strokeBorder(
                            SongGradeBadgeStyle.sssPlusBorderColor(colorScheme: colorScheme),
                            lineWidth: 0.9
                        )
                }
            }
    }
}

struct RecentRowCompactGradeBadge: View {
    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .caption2) private var fontSize: CGFloat = 10

    let grade: String

    private var normalizedGrade: String {
        grade.displayRate
    }

    var body: some View {
        Text(normalizedGrade)
            .font(.system(size: fontSize, weight: .bold).monospacedDigit())
            .foregroundStyle(SongGradeBadgeStyle.foregroundColor(for: normalizedGrade, colorScheme: colorScheme))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(SongGradeBadgeStyle.backgroundColor(for: normalizedGrade, colorScheme: colorScheme)))
            .overlay {
                if normalizedGrade == "SSS+" {
                    Capsule()
                        .strokeBorder(
                            SongGradeBadgeStyle.sssPlusBorderColor(colorScheme: colorScheme),
                            lineWidth: 0.75
                        )
                }
            }
            .lineLimit(1)
            .fixedSize()
    }
}

struct SongStatusBadge: View {
    enum Style {
        case judge
        case sync
        case clear
    }

    @Environment(\.colorScheme) private var colorScheme

    let text: String
    let style: Style

    private var foregroundColor: Color {
        switch style {
        case .judge:
            return colorScheme == .dark
                ? SongRGBColor(hex: 0xFF9F38).swiftUIColor
                : SongRGBColor(hex: 0xC65D00).swiftUIColor
        case .sync:
            return colorScheme == .dark
                ? SongRGBColor(hex: 0x4CD9C9).swiftUIColor
                : SongRGBColor(hex: 0x0F857B).swiftUIColor
        case .clear:
            return colorScheme == .dark
                ? SongRGBColor(hex: 0x4CD98A).swiftUIColor
                : SongRGBColor(hex: 0x1E9E5A).swiftUIColor
        }
    }

    private var backgroundColor: Color {
        switch style {
        case .judge:
            return SongRGBColor(hex: 0xF58220).swiftUIColor
                .opacity(colorScheme == .dark ? 0.24 : 0.16)
        case .sync:
            return SongRGBColor(hex: 0x14AEA0).swiftUIColor
                .opacity(colorScheme == .dark ? 0.24 : 0.16)
        case .clear:
            return SongRGBColor(hex: 0x1E9E5A).swiftUIColor
                .opacity(colorScheme == .dark ? 0.24 : 0.16)
        }
    }

    var body: some View {
        Text(text)
            .font(.caption.weight(.bold))
            .foregroundStyle(foregroundColor)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(Capsule().fill(backgroundColor))
    }
}

struct SongMetaCapsule: View {
    @Environment(\.colorScheme) private var colorScheme

    let text: String
    var isAccent: Bool = false
    var theme: SongGameTheme = .maimai
    var monospaced: Bool = false

    var body: some View {
        Text(text)
            .font(monospaced ? .caption.weight(.semibold).monospacedDigit() : .caption.weight(.semibold))
            .foregroundStyle(isAccent ? theme.primaryColor(for: colorScheme) : .secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background {
                if isAccent {
                    Capsule().fill(theme.softTintColor(for: colorScheme))
                } else {
                    Capsule().fill(.ultraThinMaterial)
                }
            }
            .lineLimit(1)
    }
}
