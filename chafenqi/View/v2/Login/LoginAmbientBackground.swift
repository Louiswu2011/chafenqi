//
//  LoginAmbientBackground.swift
//  chafenqi
//
//  Ambient header for the login pages: two game-colored glows under a wash. Driven by a
//  `LoginAmbientLayout` so it can grow while loading and spread into the home header on completion.
//

import SwiftUI

struct LoginAmbientBackground: View {
    let layout: LoginAmbientLayout
    /// The default game's glow is the primary one and is drawn on top.
    let primaryIsMaimai: Bool
    /// True once the hand-off spread starts; the secondary glow's color then follows a beat later.
    let isSpread: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let dark = colorScheme == .dark
        ZStack {
            // Secondary glow first, so the primary one is drawn above it.
            glow(secondary)
                .animation(.easeInOut(duration: 0.7).delay(0.15), value: isSpread)
            glow(primary)
            LinearGradient(stops: [
                .init(color: (dark ? Color.black.opacity(0.32) : Color.white.opacity(0.28)).opacity(layout.washFactor), location: 0),
                .init(color: .clear, location: layout.washClearStop),
                .init(color: Color(.systemGroupedBackground), location: 1)
            ], startPoint: .top, endPoint: .bottom)
        }
        .frame(height: layout.height)
        .accessibilityHidden(true)
    }

    private var primary: LoginAmbientBlob { primaryIsMaimai ? layout.maimai : layout.chunithm }
    private var secondary: LoginAmbientBlob { primaryIsMaimai ? layout.chunithm : layout.maimai }

    private func glow(_ blob: LoginAmbientBlob) -> some View {
        RadialGradient(colors: [blob.color.swiftUIColor, .clear], center: blob.center, startRadius: 0, endRadius: blob.endRadius)
            .scaleEffect(x: blob.scaleX, y: blob.scaleY, anchor: .center)
            .opacity(blob.opacity)
    }
}
