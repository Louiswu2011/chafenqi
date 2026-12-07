//
//  RecentShareCardView.swift
//  chafenqi
//
//  Created for chafenqi iOS 17 recent play redesign.
//

import SwiftUI

struct RecentShareCardView: View {
    @Environment(\.colorScheme) private var colorScheme

    let title: String
    let artist: String
    let theme: SongGameTheme
    let difficultyOption: SongDifficultyOption?
    let chartTypeTag: (text: String, isDX: Bool)?
    let playTimeText: String

    let scoreText: String
    let isNewRecord: Bool
    let gradeText: String
    let judgeBadgeText: String?
    let syncBadgeText: String?
    let clearBadgeText: String?

    let coverImage: UIImage?
    let ambientImage: UIImage?
    let palette: CoverColorPalette?

    let maimaiJudge: MaimaiRecentJudgeSummary?
    let maimaiSync: MaimaiSyncCompanionSummary?
    let chunithmJudge: ChunithmRecentJudgeSummary?
    var showLoss: Bool = false

    let footerText: String

    /// The exported image has a fixed width, type size and scale, independent of the device settings.
    static let cardWidth: CGFloat = 390
    static let renderScale: CGFloat = 3.0

    @MainActor
    static func renderImage<Content: View>(_ card: Content) -> UIImage? {
        let renderer = ImageRenderer(content: card.environment(\.dynamicTypeSize, .large))
        renderer.scale = renderScale
        return renderer.uiImage
    }

    private var shadowColor: Color {
        palette?.shadowColor(for: colorScheme) ?? theme.primaryColor(for: colorScheme)
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color(.systemGroupedBackground)

            CoverAmbientHeaderBackground(
                ambientImage: ambientImage,
                palette: palette,
                theme: theme,
                height: 260
            )

            VStack(alignment: .leading, spacing: 16) {
                heroHeader
                heroScoreBlock

                if let maimaiJudge {
                    MaimaiRecentJudgeCard(
                        summary: maimaiJudge,
                        showLossToggle: false,
                        showLoss: .constant(showLoss)
                    )
                }

                if let maimaiSync {
                    MaimaiSyncCompanionCard(summary: maimaiSync)
                }

                if let chunithmJudge {
                    ChunithmRecentJudgeCard(summary: chunithmJudge)
                }

                Text(footerText)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 4)
            }
            .padding(16)
            .padding(.top, 8)
        }
        .frame(width: Self.cardWidth)
        .fixedSize(horizontal: false, vertical: true)
        .environment(\.dynamicTypeSize, .large)
    }

    private var heroHeader: some View {
        HStack(alignment: .center, spacing: 14) {
            SongArtworkView(
                image: coverImage,
                size: 80,
                cornerRadius: 16,
                shadowColor: shadowColor,
                isCompact: true
            )

            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.headline.bold())
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)

                if !artist.isEmpty {
                    Text(artist)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                RecentFlowLayout(spacing: 6, lineSpacing: 4) {
                    if let difficultyOption {
                        SongDifficultyPill(
                            option: difficultyOption,
                            theme: theme,
                            showConstant: difficultyOption.displayValue != "-"
                        )
                    }
                    if let chartTypeTag {
                        RecentSolidMetaCapsule(
                            text: chartTypeTag.text,
                            isAccent: chartTypeTag.isDX,
                            theme: .maimai,
                            neutralForeground: .secondary
                        )
                    }
                    if !playTimeText.isEmpty {
                        Text(playTimeText)
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 4)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var heroScoreBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(scoreText)
                .font(.system(size: 40, weight: .bold, design: .rounded).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            RecentFlowLayout(spacing: 6, lineSpacing: 6) {
                if isNewRecord {
                    RecentNewRecordBadge()
                }
                if !gradeText.isEmpty {
                    SongGradeBadge(grade: gradeText)
                }
                if let clearBadgeText {
                    SongStatusBadge(text: clearBadgeText, style: .clear)
                }
                if let judgeBadgeText {
                    SongStatusBadge(text: judgeBadgeText, style: .judge)
                }
                if let syncBadgeText {
                    SongStatusBadge(text: syncBadgeText, style: .sync)
                }
            }
        }
    }
}
