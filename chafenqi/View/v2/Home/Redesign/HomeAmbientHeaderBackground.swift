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
    /// Total height of the wash, measured from the top of the screen; supplied by the caller so it can stretch.
    let height: CGFloat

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
        .frame(height: height)
        .frame(maxWidth: .infinity)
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

/// Pure layout maths for an ambient header that follows the scroll content and stretches on pull-down.
enum AmbientHeaderScroll {
    struct Layout: Equatable {
        /// Height to give the header view.
        let height: CGFloat
        /// Vertical offset of the header relative to the top of the scroll content.
        let offsetY: CGFloat
    }

    /// - Parameters:
    ///   - baseHeight: header height at rest, measured from the top of the screen.
    ///   - contentGlobalMinY: top of the scroll content in window coordinates (live; includes bar growth).
    ///   - contentScrollMinY: top of the scroll content in the scroll view's own coordinate space
    ///     (0 at rest, positive when pulled down, negative when scrolled up).
    ///
    /// Pulled down, the header stays pinned to the top of the screen and grows by the pull distance.
    /// Scrolled up, it moves away together with the content.
    static func layout(baseHeight: CGFloat, contentGlobalMinY: CGFloat, contentScrollMinY: CGFloat) -> Layout {
        guard baseHeight.isFinite, contentGlobalMinY.isFinite, contentScrollMinY.isFinite else {
            return Layout(height: baseHeight.isFinite ? baseHeight : 0, offsetY: 0)
        }
        return Layout(
            height: baseHeight + max(contentScrollMinY, 0),
            offsetY: min(contentScrollMinY, 0) - contentGlobalMinY
        )
    }
}

private struct AmbientHeaderFollowingScroll<Header: View>: ViewModifier {
    let height: CGFloat
    let header: (CGFloat) -> Header

    func body(content: Content) -> some View {
        content
            .background(alignment: .top) {
                GeometryReader { proxy in
                    let layout = AmbientHeaderScroll.layout(
                        baseHeight: height,
                        contentGlobalMinY: proxy.frame(in: .global).minY,
                        contentScrollMinY: proxy.frame(in: .scrollView).minY
                    )
                    header(layout.height)
                        .frame(width: proxy.size.width, height: layout.height, alignment: .top)
                        .offset(y: layout.offsetY)
                        .allowsHitTesting(false)
                }
            }
    }
}

extension View {
    /// Hosts an ambient header in the background of the scroll content (the direct child of a `ScrollView`):
    /// it moves away with the content when scrolling up and stays pinned to the top of the screen, stretched,
    /// while pulling down. The header extends up under the top bars. `height` is the height at rest measured
    /// from the top of the screen; the builder receives the current (stretched) height.
    func ambientHeaderFollowingScroll<Header: View>(
        height: CGFloat,
        @ViewBuilder _ header: @escaping (CGFloat) -> Header
    ) -> some View {
        modifier(AmbientHeaderFollowingScroll(height: height, header: header))
    }
}

#Preview("Maimai Version") {
    ZStack(alignment: .top) {
        Color(.systemGroupedBackground).ignoresSafeArea()
        HomeAmbientHeaderBackground(isMaimai: true, useVersionTheme: true, height: 300)
    }
}
