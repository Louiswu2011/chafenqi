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

        VStack(spacing: 0) {
            HomeNameplateHeroBand(
                user: user,
                metrics: resolvedMetrics,
                style: resolvedStyle
            )

            Rectangle()
                .fill(resolvedStyle.separator.swiftUIColor)
                .frame(height: 0.5)
                .zIndex(1)

            HomeNameplateKPIBar(kpis: resolvedMetrics.kpis)
                .zIndex(1)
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
        ZStack(alignment: .bottomTrailing) {
            LinearGradient(
                stops: style.surfaceStops.map(\.swiftUIStop),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Image(metrics.isMaimai ? "nameplate_salt" : "nameplate_penguin")
                .resizable()
                .scaledToFit()
                .frame(
                    width: metrics.isMaimai ? 106 : 112,
                    height: metrics.isMaimai ? 106 : 112
                )
                .padding(.trailing, metrics.isMaimai ? 6 : 4)
                .offset(y: metrics.isMaimai ? 14 : 18)
                .opacity(colorScheme == .dark ? 0.90 : 0.95)
                .allowsHitTesting(false)
                .accessibilityHidden(true)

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
                    Text(metrics.isMaimai ? "DX RATING" : "RATING")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .tracking(0.4)

                    Text(metrics.totalRatingText)
                        .font(.system(size: 36, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.primary)
                        .contentTransition(.numericText())
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .padding(.trailing, 96)
            }
            .padding(EdgeInsets(top: 15, leading: 16, bottom: 14, trailing: 16))
        }
        .frame(maxWidth: .infinity, minHeight: 126, alignment: .topLeading)
        .clipped()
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
    let kpis: [HomeNameplateKPI]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(kpis.enumerated()), id: \.element.id) { index, kpi in
                VStack(alignment: .leading, spacing: 3) {
                    Text(kpi.title)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Text(kpi.value)
                        .font(.subheadline.weight(.bold).monospacedDigit())
                        .foregroundStyle(.primary)
                        .contentTransition(.numericText())
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 11)

                if index == 1 {
                    Color(.separator)
                        .frame(width: 0.5)
                        .padding(.vertical, 11)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .background(Color(.secondarySystemGroupedBackground))
    }
}

#Preview {
    NavigationStack {
        HomeNameplate(user: CFQNUser())
            .padding()
            .background(Color(.systemGroupedBackground))
    }
}
