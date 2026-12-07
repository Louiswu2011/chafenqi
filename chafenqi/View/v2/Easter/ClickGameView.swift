//
//  ClickGameView.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/7/29.
//

import SwiftUI
import QuartzCore

struct ClickGameView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var tracker = ClickTapTracker()

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Text("隐藏彩蛋 · 连续点击下方圆形按钮，测试 16 分交互手速")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                tapPad

                HStack(spacing: 12) {
                    BPMCard(value: tracker.currentBPM, title: "当前 BPM", tint: .primary)
                    BPMCard(value: tracker.maxBPM, title: "本次最高 BPM", tint: .orange)
                }

                Text("连续点击满 \(ClickGameLogic.window + 1) 次开始估算 BPM，停顿超过 \(Int(ClickTapTracker.resetGap)) 秒自动重置")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("16 分交互测速")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("完成") { dismiss() }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("归零") { tracker.reset() }
            }
        }
        .analyticsScreen(name: "easter_egg_screen")
    }

    private var tapPad: some View {
        VStack(spacing: 4) {
            Text("\(tracker.count)")
                .font(.system(size: 64, weight: .bold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
            Text("连续敲击")
                .font(.subheadline)
        }
        .foregroundStyle(.white)
        .frame(width: 220, height: 220)
        .background(Color.orange.gradient, in: Circle())
        .contentShape(Circle())
        // minimumDuration 0 makes `onPressingChanged(true)` fire on touch down, not on release.
        .onLongPressGesture(minimumDuration: 0, maximumDistance: 100, perform: {}, onPressingChanged: { pressing in
            if pressing { tracker.registerTap(at: CACurrentMediaTime()) }
        })
        .sensoryFeedback(.impact(weight: .light), trigger: tracker.count)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("敲击区域，已敲击 \(tracker.count) 次")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { tracker.registerTap(at: CACurrentMediaTime()) }
    }
}

private struct BPMCard: View {
    let value: Double
    let title: LocalizedStringKey
    let tint: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(value, format: .number.precision(.fractionLength(0)))
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(tint)
                .contentTransition(.numericText())
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

#Preview {
    NavigationStack { ClickGameView() }
}
