//
//  HomeShimmerBlock.swift
//  chafenqi
//
//  Skeleton shimmer placeholder that degrades cleanly under Reduce Motion.
//

import SwiftUI

struct HomeShimmerBlock: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var width: CGFloat? = nil
    var height: CGFloat = 14
    var cornerRadius: CGFloat = 7

    @State private var isAnimating = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        shape
            .fill(Color(.tertiarySystemFill))
            .overlay {
                if !reduceMotion {
                    GeometryReader { proxy in
                        let width = max(proxy.size.width, 1)
                        LinearGradient(
                            colors: [
                                Color.clear,
                                Color.white.opacity(0.26),
                                Color.clear
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: width * 0.65)
                        .offset(x: isAnimating ? width * 1.15 : -width * 0.85)
                    }
                    .clipShape(shape)
                }
            }
            .frame(width: width, height: height)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.linear(duration: 1.35).repeatForever(autoreverses: false)) {
                    isAnimating = true
                }
            }
            .onChange(of: reduceMotion) { _, newValue in
                isAnimating = false
                guard !newValue else { return }
                withAnimation(.linear(duration: 1.35).repeatForever(autoreverses: false)) {
                    isAnimating = true
                }
            }
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 10) {
        HomeShimmerBlock(width: 140, height: 16, cornerRadius: 8)
        HomeShimmerBlock(height: 12, cornerRadius: 6)
    }
    .padding()
    .background(Color(.secondarySystemGroupedBackground))
}
