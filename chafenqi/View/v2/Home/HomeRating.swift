//
//  HomeRating.swift
//  chafenqi
//
//  Rating spectrum preview section (H5).
//

import SwiftUI

struct HomeRating: View {
    @ObservedObject var user: CFQNUser

    private var isMaimai: Bool {
        user.currentMode == 1
    }

    private var items: [HomeRatingSpectrumItem] {
        if isMaimai {
            return HomeRatingSpectrumLogic.maimaiItems(
                pastSlice: user.maimai.custom.pastSlice,
                currentSlice: user.maimai.custom.currentSlice,
                songList: user.data.maimai.songlist
            )
        } else {
            return HomeRatingSpectrumLogic.chunithmItems(
                best: user.chunithm.rating.best,
                new: user.chunithm.rating.new
            )
        }
    }

    var body: some View {
        let currentItems = items

        VStack(alignment: .leading, spacing: 0) {
            if currentItems.isEmpty {
                HomeSectionHeader(title: "Rating 分析", isMaimai: isMaimai)
                HomeRatingEmptyCard()
            } else {
                HomeSectionHeader(title: "Rating 分析", isMaimai: isMaimai) {
                    RatingListView(user: user)
                }

                RatingShortLook(
                    user: user,
                    items: currentItems,
                    isMaimai: isMaimai
                )
            }
        }
        #if DEBUG
        .accessibilityIdentifier("home.rating")
        #endif
    }
}

private struct HomeRatingEmptyCard: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "chart.bar.xaxis")
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(.secondary)

            Text("暂无 Rating 构成数据")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)

            Text("完成传分后即可查看 B50 / B30+N20 分布频谱")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 18)
        .padding(.vertical, 22)
        .background(
            Color(.secondarySystemGroupedBackground),
            in: .rect(cornerRadius: 20, style: .continuous)
        )
    }
}

#Preview {
    NavigationStack {
        HomeRating(user: CFQNUser())
            .padding()
            .background(Color(.systemGroupedBackground))
    }
}
