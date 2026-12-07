//
//  HomeRefreshPill.swift
//  chafenqi
//
//  Lightweight theme-tinted refresh progress capsule shown during button-triggered sync.
//

import SwiftUI

struct HomeRefreshPill: View {
    @Environment(\.colorScheme) private var colorScheme

    let prompt: String
    let isMaimai: Bool

    private var theme: SongGameTheme {
        SongGameTheme(isMaimai: isMaimai)
    }

    private var displayPrompt: String {
        let trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "正在刷新数据…" : trimmed
    }

    var body: some View {
        HStack(spacing: 7) {
            ProgressView()
                .controlSize(.mini)
                .tint(theme.primaryColor(for: colorScheme))

            Text(displayPrompt)
                .font(.caption.weight(.semibold))
                .foregroundStyle(theme.primaryColor(for: colorScheme))
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(
            Capsule()
                .fill(theme.softTintColor(for: colorScheme))
        )
        .overlay(
            Capsule()
                .strokeBorder(theme.primaryColor(for: colorScheme).opacity(0.24), lineWidth: 0.5)
        )
        .shadow(
            color: Color.black.opacity(colorScheme == .dark ? 0.34 : 0.10),
            radius: 8,
            x: 0,
            y: 3
        )
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(displayPrompt)
    }
}

#Preview {
    VStack(spacing: 12) {
        HomeRefreshPill(prompt: "正在刷新舞萌数据...", isMaimai: true)
        HomeRefreshPill(prompt: "", isMaimai: false)
    }
    .padding()
    .background(Color(.systemGroupedBackground))
}
