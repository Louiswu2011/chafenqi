//
//  TeamLoadingSkeleton.swift
//  chafenqi
//
//  T1 loading state. Mirrors the team home layout so the switch does not jump.
//

import SwiftUI

struct TeamLoadingSkeleton: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 14) {
                    HomeShimmerBlock(width: 72, height: 72, cornerRadius: 18)
                    VStack(alignment: .leading, spacing: 10) {
                        HomeShimmerBlock(width: 160, height: 22, cornerRadius: 8)
                        HomeShimmerBlock(width: 110, height: 20, cornerRadius: 8)
                    }
                }
                .padding(.top, 6)

                HomeShimmerBlock(height: 14).padding(.top, 18)
                HomeShimmerBlock(width: 250, height: 14).padding(.top, 8)
                HomeShimmerBlock(height: 118, cornerRadius: 20).padding(.top, 16)
                HomeShimmerBlock(height: 32, cornerRadius: 9).padding(.top, 18)

                TeamGroupedCard {
                    ForEach(0..<4, id: \.self) { index in
                        if index > 0 { TeamRowDivider(inset: 72) }
                        HStack(spacing: 12) {
                            HomeShimmerBlock(width: 44, height: 44, cornerRadius: 10)
                            VStack(alignment: .leading, spacing: 7) {
                                HomeShimmerBlock(width: 120, height: 15)
                                HomeShimmerBlock(width: 76, height: 12)
                            }
                            Spacer()
                            HomeShimmerBlock(width: 52, height: 18)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 11)
                    }
                }
                .padding(.top, 16)
            }
            .padding(.horizontal, 16)
        }
        .scrollDisabled(true)
        .background(Color(.systemGroupedBackground))
        .navigationTitle("团队")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("正在加载团队")
    }
}

#Preview {
    NavigationStack { TeamLoadingSkeleton() }
}
