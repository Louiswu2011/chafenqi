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

/// Pure helpers for the pull-down stretch of an ambient header.
enum AmbientHeaderScroll {
    /// Pull-down distance; zero while the content is at rest or scrolled up.
    static func overscroll(contentMinY: CGFloat) -> CGFloat {
        guard contentMinY.isFinite else { return 0 }
        return max(contentMinY, 0)
    }

    /// Vertical scale (anchored at top) that keeps the header covering the gap opened by a pull-down.
    static func stretchScale(height: CGFloat, overscroll: CGFloat) -> CGFloat {
        guard height > 0 else { return 1 }
        return 1 + overscroll / height
    }
}

private struct AmbientHeaderFollowingScroll<Header: View>: ViewModifier {
    let height: CGFloat
    let header: Header

    @State private var overscroll: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGFloat.self) { proxy in
                AmbientHeaderScroll.overscroll(contentMinY: proxy.frame(in: .scrollView).minY)
            } action: { newValue in
                overscroll = newValue
            }
            .background(alignment: .top) {
                header
                    .frame(height: height, alignment: .top)
                    .scaleEffect(
                        x: 1,
                        y: AmbientHeaderScroll.stretchScale(height: height, overscroll: overscroll),
                        anchor: .top
                    )
                    .offset(y: -overscroll)
                    .ignoresSafeArea(edges: .top)
                    .allowsHitTesting(false)
            }
    }
}

extension View {
    /// Hosts an ambient header in the scroll content's background so it moves with the content when scrolling up,
    /// and stays pinned (stretched) to the top while pulling down. Apply to the direct child of a `ScrollView`.
    func ambientHeaderFollowingScroll<Header: View>(
        height: CGFloat,
        @ViewBuilder _ header: () -> Header
    ) -> some View {
        modifier(AmbientHeaderFollowingScroll(height: height, header: header()))
    }
}

#Preview("Maimai Version") {
    ZStack(alignment: .top) {
        Color(.systemGroupedBackground).ignoresSafeArea()
        HomeAmbientHeaderBackground(isMaimai: true, useVersionTheme: true)
    }
}
