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
    /// Pull-down distance. The content rests at `scrollMinY + topInset` (global coordinates);
    /// anything below that is overscroll, anything above (scrolled up) is zero.
    static func overscroll(contentMinY: CGFloat, scrollMinY: CGFloat, topInset: CGFloat) -> CGFloat {
        guard contentMinY.isFinite, scrollMinY.isFinite, topInset.isFinite else { return 0 }
        return max(contentMinY - (scrollMinY + topInset), 0)
    }

    /// Vertical scale (anchored at top) that keeps the header covering the gap opened by a pull-down.
    static func stretchScale(height: CGFloat, overscroll: CGFloat) -> CGFloat {
        guard height > 0 else { return 1 }
        return 1 + overscroll / height
    }
}

/// Geometry of the hosting `ScrollView`, shared with the header modifier inside its content.
@Observable
final class AmbientHeaderMetrics {
    var topInset: CGFloat = 0
    var scrollMinY: CGFloat = 0
}

private struct AmbientHeaderMetricsKey: EnvironmentKey {
    static let defaultValue: AmbientHeaderMetrics? = nil
}

private extension EnvironmentValues {
    var ambientHeaderMetrics: AmbientHeaderMetrics? {
        get { self[AmbientHeaderMetricsKey.self] }
        set { self[AmbientHeaderMetricsKey.self] = newValue }
    }
}

private struct AmbientHeaderScrollHost: ViewModifier {
    @State private var metrics = AmbientHeaderMetrics()

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGSize.self) { proxy in
                CGSize(width: proxy.safeAreaInsets.top, height: proxy.frame(in: .global).minY)
            } action: { newValue in
                metrics.topInset = newValue.width
                metrics.scrollMinY = newValue.height
            }
            .environment(\.ambientHeaderMetrics, metrics)
    }
}

private struct AmbientHeaderFollowingScroll<Header: View>: ViewModifier {
    @Environment(\.ambientHeaderMetrics) private var metrics

    let height: CGFloat
    let header: Header

    @State private var contentMinY: CGFloat = 0

    func body(content: Content) -> some View {
        let topInset = max(metrics?.topInset ?? 0, 0)
        let overscroll = AmbientHeaderScroll.overscroll(
            contentMinY: contentMinY,
            scrollMinY: metrics?.scrollMinY ?? contentMinY - topInset,
            topInset: topInset
        )
        let fullHeight = height + topInset
        content
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.frame(in: .global).minY
            } action: { newValue in
                contentMinY = newValue
            }
            .background(alignment: .top) {
                header
                    .frame(height: fullHeight, alignment: .top)
                    .scaleEffect(
                        x: 1,
                        y: AmbientHeaderScroll.stretchScale(height: fullHeight, overscroll: overscroll),
                        anchor: .top
                    )
                    .offset(y: -(topInset + overscroll))
                    .allowsHitTesting(false)
            }
    }
}

extension View {
    /// Apply to the `ScrollView` itself: publishes its top inset and position for `ambientHeaderFollowingScroll`.
    func ambientHeaderScrollHost() -> some View {
        modifier(AmbientHeaderScrollHost())
    }

    /// Hosts an ambient header in the scroll content's background so it moves with the content when scrolling up,
    /// and stays pinned (stretched) to the top while pulling down. Apply to the direct child of a `ScrollView`
    /// that also uses `ambientHeaderScrollHost()`; the header extends up under the top bars.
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
