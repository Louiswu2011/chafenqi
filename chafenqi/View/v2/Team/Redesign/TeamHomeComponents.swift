//
//  TeamHomeComponents.swift
//  chafenqi
//
//  Small building blocks of the team home (T4, T6-T9): tabs, segmented bar, role tags, meter, dock shell.
//

import SwiftUI

extension TeamMember: Identifiable {}

enum TeamHomeTab: String, CaseIterable, Identifiable {
    case members, activity, course, bulletin

    var id: String { rawValue }

    var title: String {
        switch self {
        case .members: "成员"
        case .activity: "动态"
        case .course: "组曲挑战"
        case .bulletin: "留言板"
        }
    }
}

/// Four-segment control that looks like the system one but lets every segment carry its own identifier.
struct TeamSegmentedBar: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var thumbSpace

    @Binding var selection: TeamHomeTab

    var body: some View {
        HStack(spacing: 2) {
            ForEach(TeamHomeTab.allCases) { tab in
                Button {
                    selection = tab
                } label: {
                    Text(tab.title)
                        .font(.subheadline.weight(selection == tab ? .semibold : .regular))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .background {
                            if selection == tab {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(Color(.secondarySystemGroupedBackground))
                                    .shadow(color: .black.opacity(0.12), radius: 3, y: 2)
                                    .matchedGeometryEffect(id: "thumb", in: thumbSpace)
                            }
                        }
                        // The pill stays 32pt; the tap area is the full 44pt row.
                        .frame(minHeight: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == tab ? .isSelected : [])
                .accessibilityShowsLargeContentViewer { Text(tab.title) }
                .teamDebugID("team.segment.\(tab.rawValue)")
            }
        }
        .padding(.horizontal, 2)
        .background {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color(.tertiarySystemFill))
                .frame(height: 36)
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: selection)
        .sensoryFeedback(.selection, trigger: selection)
        // Like the system segmented control: four labels cannot grow past the largest standard size
        // (the large content viewer shows the full label).
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

/// "队长" / "我" text tag (no crown).
struct TeamRoleTag: View {
    enum Kind { case leader, me }

    @Environment(\.colorScheme) private var colorScheme

    let kind: Kind
    var theme: SongGameTheme = .maimai

    var body: some View {
        Text(kind == .leader ? "队长" : "我")
            .font(.caption2.weight(.bold))
            .foregroundStyle(kind == .leader ? Color(.systemOrange) : theme.primaryColor(for: colorScheme))
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(
                kind == .leader ? Color(.systemOrange).opacity(0.15) : theme.softTintColor(for: colorScheme),
                in: .rect(cornerRadius: 5, style: .continuous))
            .fixedSize()
    }
}

/// 6pt rounded progress bar.
struct TeamMeter: View {
    let progress: Double
    let color: Color

    var body: some View {
        Capsule()
            .fill(Color(.tertiarySystemFill))
            .frame(height: 6)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule().fill(color).frame(width: proxy.size.width * min(max(progress, 0), 1))
                }
            }
            .accessibilityHidden(true)
    }
}

/// Text clamped to `lineLimit` with an inline "展开全部 / 收起" toggle. Whether the text is really
/// truncated is measured, not estimated from its length: the visible text reports its own height while
/// collapsed, and one hidden unclamped copy reports the full height.
struct TeamExpandableText: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let text: String
    var lineLimit = 2
    var font: Font = .callout
    var color: Color = .secondary

    @State private var expanded = false
    /// Height of the visible text while it is clamped; not updated while expanded.
    @State private var clampedHeight: CGFloat = 0
    @State private var fullHeight: CGFloat = 0

    /// Needs a small tolerance: both heights come from the same font, so equal means "fits".
    private var needsToggle: Bool { fullHeight > clampedHeight + 1 }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(text)
                .font(font)
                .foregroundStyle(color)
                .lineLimit(expanded ? nil : lineLimit)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                    if !expanded { clampedHeight = $0 }
                }
                .background { measurement }
            if needsToggle {
                Button(expanded ? "收起" : "展开全部") {
                    withAnimation(reduceMotion ? nil : .snappy) { expanded.toggle() }
                }
                .font(font)
                .buttonStyle(.borderless)
                .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                .contentShape(.rect)
                .accessibilityHint(expanded ? "收起全文" : "显示全文")
            }
        }
    }

    /// One invisible unclamped copy of the text. It does not affect layout.
    private var measurement: some View {
        Text(text).font(font)
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { fullHeight = $0 }
            .opacity(0)
            .accessibilityHidden(true)
    }
}

/// Floating bar shell shared by the course dock: bar material, hairline on top, bottom safe area respected.
struct TeamDockContainer<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 8)
            .teamContentColumn()
            .teamBarBackground()
            .overlay(alignment: .top) { Divider() }
            .accessibilityElement(children: .combine)
            .accessibilityShowsLargeContentViewer()
            // A floating bar must not eat the screen: cap its text at the largest standard size.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}
