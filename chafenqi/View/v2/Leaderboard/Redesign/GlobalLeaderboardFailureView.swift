//
//  GlobalLeaderboardFailureView.swift
//  chafenqi
//
//  Failure state inside the leaderboard card: reason plus a retry button.
//

import SwiftUI

struct GlobalLeaderboardFailureView: View {
    let message: String
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle")
                .font(.largeTitle)
                .foregroundStyle(.red)
                .accessibilityHidden(true)
            Text("排行榜加载失败")
                .font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("重试", action: onRetry)
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .padding(.top, 8)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 44)
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    GlobalLeaderboardFailureView(message: "网络请求超时") {}
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20, style: .continuous))
        .padding()
}
