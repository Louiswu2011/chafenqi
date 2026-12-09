//
//  RatingGridView.swift
//  chafenqi
//
//  5-column cover wall for a B table, with difficulty ring, rank and FC/AP corner badge.
//

import SwiftUI

struct RatingGridView: View {
    let user: CFQNUser
    let rows: [RatingRowModel]
    let isMaimai: Bool
    let showsScore: Bool
    let dimsCapped: Bool

    @State private var availableWidth: CGFloat = 330

    private static let columns = 5
    private static let spacing: CGFloat = 6
    private static let padding: CGFloat = 10

    private var tileSize: CGFloat {
        let inner = availableWidth - Self.padding * 2 - Self.spacing * CGFloat(Self.columns - 1)
        return max((inner / CGFloat(Self.columns)).rounded(.down), 40)
    }

    var body: some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.fixed(tileSize), spacing: Self.spacing), count: Self.columns),
            spacing: Self.spacing
        ) {
            ForEach(rows) { row in
                RatingSongLink(user: user, row: row) {
                    RatingGridTile(
                        row: row, isMaimai: isMaimai, size: tileSize,
                        valueText: showsScore ? row.gridScoreText : row.ratingText,
                        isScoreValue: showsScore
                    )
                    .opacity(dimsCapped && row.tip == nil ? 0.35 : 1)
                }
            }
        }
        .padding(Self.padding)
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { availableWidth = $0 }
    }
}

struct RatingGridTile: View {
    let row: RatingRowModel
    let isMaimai: Bool
    let size: CGFloat
    let valueText: String
    let isScoreValue: Bool

    private var theme: SongGameTheme { SongGameTheme(isMaimai: isMaimai) }

    var body: some View {
        SongCoverView(
            coverURL: row.coverURL, size: size, cornerRadius: 10, withShadow: false,
            diffColor: theme.difficultyColor(for: row.levelIndex)
        )
        .overlay(alignment: .topLeading) {
            Text(verbatim: "\(row.rank)")
                .font(.system(size: 9.5, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(.white)
                .padding(.horizontal, 4)
                .frame(minWidth: 17, minHeight: 15)
                .background(.black.opacity(0.48), in: .capsule)
                .padding(4)
        }
        .overlay(alignment: .topTrailing) {
            if let badge = row.judgeBadge, let style = RatingAnalysisLogic.cornerBadgeStyle(badge) {
                RatingCornerBadge(text: badge, style: style)
                    .padding(4)
            }
        }
        .overlay(alignment: .bottom) {
            Text(valueText)
                .font(.system(size: isScoreValue ? 10 : 12, weight: .bold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.top, 10)
                .padding(.bottom, 4)
                .background(
                    LinearGradient(colors: [.clear, .black.opacity(0.62)], startPoint: .top, endPoint: .bottom)
                )
                .clipShape(.rect(bottomLeadingRadius: 10, bottomTrailingRadius: 10, style: .continuous))
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        var parts = ["第\(row.rank)名", row.title, "单曲 Rating \(row.ratingText)", row.scoreText]
        if let judge = row.judgeBadge { parts.append(judge) }
        return parts.filter { !$0.isEmpty }.joined(separator: "，")
    }
}

struct RatingCornerBadge: View {
    let text: String
    let style: RatingCornerBadgeStyle

    var body: some View {
        Text(text)
            .font(.system(size: 9, weight: .heavy))
            .lineLimit(1)
            .padding(.horizontal, 4)
            .frame(minHeight: 15)
            .foregroundStyle(foreground)
            .background(background, in: .rect(cornerRadius: 4, style: .continuous))
            .shadow(color: .black.opacity(0.3), radius: 1.5, y: 1)
    }

    private var foreground: Color {
        switch style {
        case .fc: .white
        case .ap, .apPlus: Color(red: 0.239, green: 0.165, blue: 0)
        }
    }

    private var background: AnyShapeStyle {
        switch style {
        case .fc:
            AnyShapeStyle(Color(red: 0.122, green: 0.682, blue: 0.388))
        case .ap:
            AnyShapeStyle(LinearGradient(
                colors: [Color(red: 1, green: 0.886, blue: 0.478), Color(red: 0.961, green: 0.722, blue: 0.18)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            ))
        case .apPlus:
            AnyShapeStyle(LinearGradient(
                stops: [
                    .init(color: Color(red: 1, green: 0.953, blue: 0.69), location: 0),
                    .init(color: Color(red: 0.961, green: 0.722, blue: 0.18), location: 0.55),
                    .init(color: Color(red: 1, green: 0.604, blue: 0.235), location: 1),
                ],
                startPoint: .topLeading, endPoint: .bottomTrailing
            ))
        }
    }
}
