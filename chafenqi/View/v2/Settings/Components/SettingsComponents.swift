//
//  SettingsComponents.swift
//  chafenqi
//
//  Shared building blocks for the redesigned settings pages.
//

import SwiftUI

// MARK: - List style

extension View {
    /// Shared list look for every settings page: inset grouped with 48pt minimum rows.
    func settingsListStyle() -> some View {
        self
            .listStyle(.insetGrouped)
            .environment(\.defaultMinListRowHeight, 48)
    }
}

// MARK: - Icon badge

enum SettingsBadgeColor {
    static let blue = Color(.systemBlue)
    static let amber = Color(red: 0.91, green: 0.62, blue: 0.10)
    static let green = Color(.systemGreen)
    static let teal = Color(.systemTeal)
    static let purple = Color(.systemPurple)
    static let slate = Color(.systemGray)
    static let indigo = Color(.systemIndigo)
    static let orange = Color(.systemOrange)
    static let pink = Color(.systemPink)
    static let red = Color(.systemRed)
    static let maimai = Color(red: 0.184, green: 0.486, blue: 0.965)
    static let chunithm = Color(red: 0.788, green: 0.525, blue: 0)
}

struct SettingsIconBadge: View {
    let systemName: String
    let color: Color

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 29, height: 29)
            .background(color, in: RoundedRectangle(cornerRadius: 7.5, style: .continuous))
            .accessibilityHidden(true)
    }
}

// MARK: - Rows

/// Icon + title + optional subtitle + optional trailing summary. Meant to be used as a label
/// of `NavigationLink`, `Toggle` or `Button`.
struct SettingsRowLabel: View {
    let title: LocalizedStringKey
    var subtitle: String?
    var systemName: String
    var color: Color
    var trailing: String?

    var body: some View {
        HStack(spacing: 12) {
            SettingsIconBadge(systemName: systemName, color: color)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            if let trailing, !trailing.isEmpty {
                Spacer(minLength: 8)
                Text(trailing)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 2)
    }
}

/// External link row: trailing `arrow.up.right` distinguishes it from in-app pushes.
struct SettingsExternalLinkRow: View {
    let title: LocalizedStringKey
    var subtitle: String?
    var systemName: String
    var color: Color
    let destination: URL

    var body: some View {
        Link(destination: destination) {
            HStack {
                SettingsRowLabel(title: title, subtitle: subtitle, systemName: systemName, color: color)
                Spacer(minLength: 8)
                Image(systemName: "arrow.up.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .foregroundStyle(.primary)
    }
}

// MARK: - Capsules

struct SettingsProCapsule: View {
    private static let foreground = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 1.0, green: 0.82, blue: 0.40, alpha: 1)       // #FFD166
            : UIColor(red: 0.549, green: 0.361, blue: 0.0, alpha: 1)     // #8C5C00
    })
    private static let background = Color(UIColor { trait in
        let gold = UIColor(red: 0.96, green: 0.77, blue: 0.30, alpha: 1)
        return gold.withAlphaComponent(trait.userInterfaceStyle == .dark ? 0.28 : 0.22)
    })

    var body: some View {
        Text("PRO")
            .font(.caption2.weight(.bold))
            .foregroundStyle(Self.foreground)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(Self.background, in: Capsule())
            .accessibilityLabel("PRO 会员")
    }
}

struct SettingsTextCapsule: View {
    let text: String
    var color: Color = SettingsBadgeColor.blue

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.14), in: Capsule())
    }
}

struct SettingsStatusDot: View {
    let text: String
    let color: Color

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(text).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Primary button

struct SettingsPrimaryButtonStyle: ButtonStyle {
    let theme: SongGameTheme
    var isLoading = false

    func makeBody(configuration: Configuration) -> some View {
        Content(configuration: configuration, theme: theme, isLoading: isLoading)
    }

    private struct Content: View {
        let configuration: Configuration
        let theme: SongGameTheme
        let isLoading: Bool
        @Environment(\.colorScheme) private var colorScheme
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            let foreground = theme.primaryButtonForegroundColor(for: colorScheme)
            ZStack {
                configuration.label.opacity(isLoading ? 0 : 1)
                if isLoading { ProgressView().tint(foreground) }
            }
            .font(.headline)
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(
                theme.primaryColor(for: colorScheme),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1) : 0.45)
        }
    }
}

/// A full-width primary button in its own `List` section, so it keeps a gap from the input card above
/// and lines up with the card edges.
struct SettingsPrimaryButtonSection<Label: View>: View {
    let theme: SongGameTheme
    var isLoading = false
    var isDisabled = false
    let action: () -> Void
    @ViewBuilder let label: Label

    var body: some View {
        Section {
            Button(action: action) { label }
                .buttonStyle(SettingsPrimaryButtonStyle(theme: theme, isLoading: isLoading))
                .disabled(isDisabled || isLoading)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
        }
        .listSectionSpacing(12)
    }
}

extension SongGameTheme {
    /// The game the user is currently browsing (`0` is CHUNITHM, `1` is maimai DX).
    init(currentMode: Int) {
        self.init(isMaimai: currentMode == 1)
    }
}
