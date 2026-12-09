//
//  HomeDelta.swift
//  chafenqi
//
//  Attendance and delta summary section (H6).
//

import SwiftUI

struct HomeDelta: View {
    @ObservedObject var user: CFQNUser
    var onSwitchTab: ((RootTab) -> Void)? = nil

    private var isMaimai: Bool {
        user.currentMode == 1
    }

    private var items: [HomeDeltaDayItem] {
        if isMaimai {
            return HomeDeltaCardLogic.maimaiItems(
                from: user.maimai.custom.dayRecords,
                pricePerTrack: user.maiPricePerTrack
            )
        } else {
            return HomeDeltaCardLogic.chunithmItems(
                from: user.chunithm.custom.dayRecords,
                pricePerTrack: user.chuPricePerTrack
            )
        }
    }

    private var allSessions: [DeltaSessionItem] {
        if isMaimai {
            return DeltaRedesignLogic.maimaiSessions(
                from: user.maimai.custom.dayRecords,
                pricePerTrack: user.maiPricePerTrack
            )
        } else {
            return DeltaRedesignLogic.chunithmSessions(
                from: user.chunithm.custom.dayRecords,
                pricePerTrack: user.chuPricePerTrack
            )
        }
    }

    var body: some View {
        let currentItems = items
        let currentSessions = allSessions

        VStack(alignment: .leading, spacing: 0) {
            if !user.isPremium {
                HomeSectionHeader(
                    title: "出勤记录",
                    isMaimai: isMaimai
                )
                HomeProLockCard(
                    title: "出勤与趋势追踪",
                    subtitle: "会员可查看单日出勤、消费与 Rating 趋势",
                    isMaimai: isMaimai
                ) {
                    NotPremiumView(user: user)
                }
            } else if currentItems.isEmpty {
                HomeSectionHeader(title: "出勤记录", isMaimai: isMaimai)
                HomeDeltaEmptyCard()
            } else {
                HomeSectionHeader(title: "出勤记录", isMaimai: isMaimai) {
                    DeltaListView(user: user, onSwitchTab: onSwitchTab)
                }
                DeltaShortLook(
                    user: user,
                    items: currentItems,
                    isMaimai: isMaimai,
                    allSessions: currentSessions
                )
            }
        }
    }
}

private struct HomeDeltaEmptyCard: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "calendar.badge.clock")
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(.secondary)

            Text("暂无出勤趋势记录")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)

            Text("完成传分后即可查看单日出勤时长、花销与 Rating 变化")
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
        HomeDelta(user: CFQNUser())
            .padding()
            .background(Color(.systemGroupedBackground))
    }
}
