//
//  GlobalLeaderboardSelfBar.swift
//  chafenqi
//
//  Pinned "my rank" bar shown at the bottom of the national leaderboard.
//

import SwiftUI

struct GlobalLeaderboardSelfBar: View {
    @Environment(\.colorScheme) private var colorScheme

    let state: GlobalLeaderboardSelfBarState
    let displayName: String
    let kind: GlobalLeaderboardKind
    let isMaimai: Bool
    let theme: SongGameTheme
    var onTap: (() -> Void)? = nil
    var onGoToUpdater: (() -> Void)? = nil

    var body: some View {
        Group {
            if state.isTappable, let onTap {
                Button(action: onTap) { barContent }
                    .buttonStyle(.plain)
                    .accessibilityHint("轻点定位到排行榜中的我的条目")
            } else {
                barContent
                    .accessibilityElement(children: .contain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: 680)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(
                stops: [
                    .init(color: Color(.systemGroupedBackground).opacity(0), location: 0),
                    .init(color: Color(.systemGroupedBackground).opacity(0.75), location: 0.42),
                    .init(color: Color(.systemGroupedBackground).opacity(0.95), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)
        )
    }

    private var barContent: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        return HStack(spacing: 10) {
            rankLabel
            VStack(alignment: .leading, spacing: 1) {
                Text(state.title ?? displayName)
                    .font(.subheadline.weight(.bold))
                    .lineLimit(1)
                    .truncationMode(.tail)
                if let subtitle = state.subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background {
            shape
                .fill(.ultraThinMaterial)
                .overlay { shape.fill(theme.primaryColor(for: colorScheme).opacity(colorScheme == .dark ? 0.12 : 0.07)) }
                .overlay {
                    shape.strokeBorder(
                        colorScheme == .dark ? Color.white.opacity(0.22) : Color.black.opacity(0.08),
                        lineWidth: 0.6
                    )
                }
        }
        .shadow(color: .black.opacity(colorScheme == .dark ? 0.45 : 0.14), radius: 14, x: 0, y: 6)
        .contentShape(shape)
    }

    @ViewBuilder
    private var rankLabel: some View {
        switch state {
        case .onBoard(let rank, _, _), .offBoard(let rank, _, _):
            Text(verbatim: "#\(HomeRedesignFormatting.groupedInteger(rank))")
                .font(.headline.monospacedDigit())
                .foregroundStyle(theme.primaryColor(for: colorScheme))
                .lineLimit(1)
                .frame(minWidth: 40, alignment: .leading)
        case .unranked:
            Text(verbatim: "—")
                .font(.headline)
                .foregroundStyle(.secondary)
                .frame(minWidth: 40, alignment: .leading)
        }
    }

    @ViewBuilder
    private var trailing: some View {
        switch state {
        case .onBoard(_, let value, _), .offBoard(_, let value, _):
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(kind.formatted(value, isMaimai: isMaimai))
                    .font(.subheadline.weight(.bold).monospacedDigit())
                let unit = kind.unit(isMaimai: isMaimai)
                if !unit.isEmpty {
                    Text(unit)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .lineLimit(1)
            .fixedSize()
        case .unranked:
            if state.showsUploadButton, let onGoToUpdater {
                Button("去传分", action: onGoToUpdater)
                    .font(.footnote.weight(.semibold))
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .tint(theme.primaryColor(for: colorScheme))
                    .controlSize(.small)
            }
        }
    }
}

#Preview {
    VStack {
        GlobalLeaderboardSelfBar(
            state: .offBoard(rank: 37, value: 16000, loadedCount: 100),
            displayName: "我自己", kind: .rating, isMaimai: true, theme: .maimai
        )
        GlobalLeaderboardSelfBar(
            state: .unranked(kind: .rating),
            displayName: "我自己", kind: .rating, isMaimai: true, theme: .maimai, onGoToUpdater: {}
        )
    }
}
