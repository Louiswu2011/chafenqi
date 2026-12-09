//
//  GlobalLeaderboardSkeletonView.swift
//  chafenqi
//
//  Nine placeholder rows shown while a segment's first page loads.
//

import SwiftUI

struct GlobalLeaderboardSkeletonView: View {
    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<9, id: \.self) { index in
                HStack(spacing: 8) {
                    HomeShimmerBlock(width: index < 3 ? 36 : 28, height: index < 3 ? 22 : 14, cornerRadius: 11)
                        .frame(width: 48, alignment: .leading)
                    HomeShimmerBlock(width: CGFloat(110 + (index * 37) % 80), height: 14, cornerRadius: 6)
                    Spacer(minLength: 8)
                    HomeShimmerBlock(width: CGFloat(50 + (index * 13) % 20), height: 14, cornerRadius: 6)
                }
                .padding(.leading, 12)
                .padding(.trailing, 16)
                .padding(.vertical, 15)
                .overlay(alignment: .top) {
                    if index > 0 {
                        Color(.separator).frame(height: 0.5)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("排行榜加载中")
    }
}

#Preview {
    GlobalLeaderboardSkeletonView()
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20, style: .continuous))
        .padding()
}
