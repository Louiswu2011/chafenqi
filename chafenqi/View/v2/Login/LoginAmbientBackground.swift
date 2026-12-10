//
//  LoginAmbientBackground.swift
//  chafenqi
//
//  Static ambient header for the login pages: two soft game-colored glows under a wash.
//

import SwiftUI

struct LoginAmbientBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    private static let height: CGFloat = 400
    private static let glowRadius: CGFloat = 204

    var body: some View {
        let dark = colorScheme == .dark
        ZStack {
            RadialGradient(
                colors: [LoginPalette.color(dark ? 0x4DA3FF : 0x2F7CF6, dark ? 0.34 : 0.30), .clear],
                center: UnitPoint(x: 0.12, y: 0.04), startRadius: 0, endRadius: Self.glowRadius)
            RadialGradient(
                colors: [LoginPalette.color(dark ? 0xF5B82E : 0xEBA800, 0.26), .clear],
                center: UnitPoint(x: 0.90, y: 0.18), startRadius: 0, endRadius: Self.glowRadius)
            LinearGradient(stops: [
                .init(color: dark ? .black.opacity(0.32) : .white.opacity(0.28), location: 0),
                .init(color: .clear, location: 0.42),
                .init(color: Color(.systemGroupedBackground), location: 1)
            ], startPoint: .top, endPoint: .bottom)
        }
        .frame(height: Self.height)
        .accessibilityHidden(true)
    }
}
