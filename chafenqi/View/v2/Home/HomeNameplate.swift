//
//  HomeNameplate.swift
//  chafenqi
//
//  Hero player nameplate card (H2) with adaptive palette, mascot crop, and 3-cell KPI bar.
//

import SwiftUI

struct HomeNameplate: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ObservedObject var user: CFQNUser

    private var metrics: HomeNameplateMetrics {
        HomeNameplateMetrics.from(user: user)
    }

    private var style: HomeNameplateStyle {
        HomeNameplateStyle.resolve(
            isMaimai: metrics.isMaimai,
            useVersionTheme: user.homeUseCurrentVersionTheme,
            colorScheme: colorScheme
        )
    }

    var body: some View {
        let resolvedMetrics = metrics
        let resolvedStyle = style

        ZStack(alignment: .bottomTrailing) {
            LinearGradient(
                stops: resolvedStyle.surfaceStops.map(\.swiftUIStop),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Image(resolvedMetrics.isMaimai ? "nameplate_salt" : "nameplate_penguin")
                .resizable()
                .scaledToFit()
                .frame(
                    width: resolvedMetrics.isMaimai ? 114 : 120,
                    height: resolvedMetrics.isMaimai ? 114 : 120
                )
                .padding(.trailing, resolvedMetrics.isMaimai ? 6 : 4)
                .padding(.bottom, resolvedMetrics.isMaimai ? 32 : 28)
                .opacity(colorScheme == .dark ? 0.90 : 0.95)
                .allowsHitTesting(false)
                .accessibilityHidden(true)

            VStack(spacing: 0) {
                HomeNameplateHeroBand(
                    user: user,
                    metrics: resolvedMetrics,
                    style: resolvedStyle
                )

                Rectangle()
                    .fill(resolvedStyle.separator.swiftUIColor)
                    .frame(height: 0.5)

                HomeNameplateKPIBar(
                    kpis: resolvedMetrics.kpis,
                    separatorColor: resolvedStyle.separator.swiftUIColor
                )
            }
        }
        .clipShape(.rect(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(resolvedStyle.border.swiftUIColor, lineWidth: 0.5)
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.28), value: resolvedMetrics.isMaimai)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.28), value: user.homeUseCurrentVersionTheme)
    }
}

private struct HomeNameplateHeroBand: View {
    @Environment(\.colorScheme) private var colorScheme

    @ObservedObject var user: CFQNUser
    let metrics: HomeNameplateMetrics
    let style: HomeNameplateStyle

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(metrics.nickname)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Text(metrics.updatedAtText)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                NavigationLink {
                    profileDestination
                } label: {
                    HStack(spacing: 3) {
                        Text("玩家档案")
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 10)
                    .frame(height: 30)
                    .background(style.pillBackground.swiftUIColor, in: Capsule())
                    .overlay {
                        Capsule()
                            .strokeBorder(style.pillBorder.swiftUIColor, lineWidth: 0.5)
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Rating")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)

                Text(metrics.totalRatingText)
                    .font(.system(size: 38, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.primary)
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.trailing, 96)
        }
        .padding(EdgeInsets(top: 15, leading: 16, bottom: 14, trailing: 16))
        .frame(maxWidth: .infinity, minHeight: 126, alignment: .topLeading)
    }

    @ViewBuilder
    private var profileDestination: some View {
        if user.isPremium {
            if metrics.isMaimai {
                PlayerMaimaiInfoView(user: user)
            } else {
                PlayerChunithmInfoView(user: user)
            }
        } else {
            NotPremiumView(user: user)
        }
    }
}

private struct HomeNameplateKPIBar: View {
    @Environment(\.colorScheme) private var colorScheme

    let kpis: [HomeNameplateKPI]
    let separatorColor: Color

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(kpis.enumerated()), id: \.element.id) { index, kpi in
                VStack(alignment: .center, spacing: 2) {
                    Text(kpi.title)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Text(kpi.value)
                        .font(.system(size: 16, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.primary)
                        .contentTransition(.numericText())
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.horizontal, 8)
                .padding(.vertical, 10)

                if index == 1 {
                    separatorColor
                        .frame(width: 0.5)
                        .padding(.vertical, 11)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .background {
            ZStack {
                Rectangle()
                    .fill(.ultraThinMaterial)

                Rectangle()
                    .fill(
                        colorScheme == .dark
                            ? Color.black.opacity(0.18)
                            : Color.white.opacity(0.32)
                    )
            }
        }
    }
}

#Preview {
    NavigationStack {
        HomeNameplate(user: CFQNUser())
            .padding()
            .background(Color(.systemGroupedBackground))
    }
}
