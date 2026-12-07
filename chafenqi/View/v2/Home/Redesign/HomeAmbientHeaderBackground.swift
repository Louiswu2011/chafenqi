//
//  HomeAmbientHeaderBackground.swift
//  chafenqi
//
//  Ambient three-layer top wash behind the home scroll view.
//

import SwiftUI

struct HomeAmbientHeaderBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let isMaimai: Bool
    let useVersionTheme: Bool

    private var style: HomeNameplateStyle {
        HomeNameplateStyle.resolve(
            isMaimai: isMaimai,
            useVersionTheme: useVersionTheme,
            colorScheme: colorScheme
        )
    }

    var body: some View {
        let resolved = style
        ZStack {
            LinearGradient(
                colors: [
                    resolved.ambientPrimary.swiftUIColor,
                    Color.clear
                ],
                startPoint: .top,
                endPoint: UnitPoint(x: 0.5, y: 0.78)
            )

            RadialGradient(
                colors: [
                    resolved.ambientPrimary.swiftUIColor,
                    Color.clear
                ],
                center: UnitPoint(x: 0.14, y: -0.05),
                startRadius: 10,
                endRadius: 280
            )

            RadialGradient(
                colors: [
                    resolved.ambientSecondary.swiftUIColor,
                    Color.clear
                ],
                center: UnitPoint(x: 0.90, y: 0.04),
                startRadius: 10,
                endRadius: 240
            )
        }
        .frame(height: 300)
        .frame(maxWidth: .infinity)
        .ignoresSafeArea(edges: .top)
        .allowsHitTesting(false)
        .animation(
            reduceMotion ? nil : .easeInOut(duration: 0.35),
            value: isMaimai
        )
        .animation(
            reduceMotion ? nil : .easeInOut(duration: 0.35),
            value: useVersionTheme
        )
    }
}

#Preview("Maimai Version") {
    ZStack(alignment: .top) {
        Color(.systemGroupedBackground).ignoresSafeArea()
        HomeAmbientHeaderBackground(isMaimai: true, useVersionTheme: true)
    }
}
