//
//  ClickGameLogic.swift
//  chafenqi
//

import Foundation

/// 16 分交互测速的纯计算。
enum ClickGameLogic {
    /// 估算 BPM 所需的最少（也是取样的）间隔数。
    static let window = 16

    /// 取最近 `window` 个点击间隔的平均值；16 分音符间隔为 `15 / BPM` 秒。数据不足时为 0。
    static func bpm(intervals: [TimeInterval]) -> Double {
        let recent = intervals.suffix(window)
        guard recent.count >= window else { return 0 }
        let average = recent.reduce(0, +) / Double(recent.count)
        return average > 0 ? 15 / average : 0
    }
}

/// 记录点击时间，计算当前与最高 BPM。时间由调用方传入，便于测试。
struct ClickTapTracker: Equatable {
    /// 两次点击间隔超过该秒数就开始新一轮。
    static let resetGap: TimeInterval = 5

    private(set) var count = 0
    private(set) var currentBPM: Double = 0
    private(set) var maxBPM: Double = 0
    private var intervals: [TimeInterval] = []
    private var lastTap: TimeInterval?

    mutating func registerTap(at time: TimeInterval) {
        if let lastTap, time - lastTap > Self.resetGap {
            intervals = []
            count = 0
            currentBPM = 0
            self.lastTap = nil
        }
        if let previous = lastTap {
            intervals.append(time - previous)
            if intervals.count > ClickGameLogic.window {
                intervals.removeFirst(intervals.count - ClickGameLogic.window)
            }
        }
        lastTap = time
        count += 1
        currentBPM = ClickGameLogic.bpm(intervals: intervals)
        maxBPM = max(maxBPM, currentBPM)
    }

    mutating func reset() {
        self = ClickTapTracker()
    }
}
