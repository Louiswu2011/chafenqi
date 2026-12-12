//
//  UpdaterRedesignTests.swift
//  chafenqiTests
//

import XCTest
import NetworkExtension
import SwiftUI
@testable import chafenqi

final class UpdaterRedesignTests: XCTestCase {

    // MARK: - 1. UpdaterGameKind

    func testGameKindMappingAndTheme() {
        XCTAssertEqual(UpdaterGameKind(mode: 0), .chunithm)
        XCTAssertEqual(UpdaterGameKind(mode: 1), .maimai)
        XCTAssertEqual(UpdaterGameKind.maimai.qrCodeMode, 1)
        XCTAssertEqual(UpdaterGameKind.chunithm.qrCodeMode, 0)
        XCTAssertEqual(UpdaterGameKind.maimai.displayName, "舞萌DX")
        XCTAssertEqual(UpdaterGameKind.chunithm.displayName, "中二节奏")
        XCTAssertEqual(UpdaterGameKind.maimai.theme, .maimai)
        XCTAssertEqual(UpdaterGameKind.chunithm.theme, .chunithm)
    }

    // MARK: - 2. UpdaterProxyDisplayState

    func testProxyDisplayStateMappingForAllStatuses() {
        let nilState = UpdaterProxyDisplayState(status: nil)
        XCTAssertEqual(nilState, .disconnected)
        XCTAssertEqual(nilState.statusText, "未连接")
        XCTAssertEqual(nilState.tone, .neutral)
        XCTAssertFalse(nilState.isDisplayedOn)

        let disconnectedState = UpdaterProxyDisplayState(status: .disconnected)
        XCTAssertEqual(disconnectedState, .disconnected)
        XCTAssertEqual(disconnectedState.statusText, "未连接")
        XCTAssertEqual(disconnectedState.tone, .neutral)
        XCTAssertFalse(disconnectedState.isDisplayedOn)

        let invalidState = UpdaterProxyDisplayState(status: .invalid)
        XCTAssertEqual(invalidState, .disconnected)
        XCTAssertEqual(invalidState.statusText, "未连接")
        XCTAssertEqual(invalidState.tone, .neutral)
        XCTAssertFalse(invalidState.isDisplayedOn)

        let connectingState = UpdaterProxyDisplayState(status: .connecting)
        XCTAssertEqual(connectingState, .connecting)
        XCTAssertEqual(connectingState.statusText, "连接中…")
        XCTAssertEqual(connectingState.tone, .accent)
        XCTAssertTrue(connectingState.isDisplayedOn)

        let reassertingState = UpdaterProxyDisplayState(status: .reasserting)
        XCTAssertEqual(reassertingState, .connecting)
        XCTAssertEqual(reassertingState.statusText, "连接中…")
        XCTAssertEqual(reassertingState.tone, .accent)
        XCTAssertTrue(reassertingState.isDisplayedOn)

        let disconnectingState = UpdaterProxyDisplayState(status: .disconnecting)
        XCTAssertEqual(disconnectingState, .disconnecting)
        XCTAssertEqual(disconnectingState.statusText, "断开中…")
        XCTAssertEqual(disconnectingState.tone, .neutral)
        XCTAssertFalse(disconnectingState.isDisplayedOn)

        let connectedState = UpdaterProxyDisplayState(status: .connected)
        XCTAssertEqual(connectedState, .connected)
        XCTAssertEqual(connectedState.statusText, "已连接")
        XCTAssertEqual(connectedState.tone, .connected)
        XCTAssertTrue(connectedState.isDisplayedOn)
    }

    // MARK: - 3. UpdaterServerHealth

    func testServerHealthBoundaryThresholdsAndFormatting() {
        let loading = UpdaterServerHealth.loading
        XCTAssertEqual(loading.statusText, "加载中…")
        XCTAssertNil(loading.formattedDuration)
        XCTAssertEqual(loading.inlineDisplayText, "加载中…")
        XCTAssertEqual(loading.tone, .neutral)

        // Unavailable inputs
        for value in [nil, -1.0, 0.0, Double.nan, Double.infinity, -Double.infinity] as [Double?] {
            let health = UpdaterServerHealth.from(averageSeconds: value)
            XCTAssertEqual(health, .unavailable, "Expected unavailable for \(String(describing: value))")
            XCTAssertEqual(health.statusText, "暂无数据")
            XCTAssertNil(health.formattedDuration)
            XCTAssertEqual(health.inlineDisplayText, "暂无数据")
            XCTAssertEqual(health.tone, .neutral)
        }

        // Smooth: 0 < t <= 45
        let smoothSample = UpdaterServerHealth.from(averageSeconds: 18.4)
        XCTAssertEqual(smoothSample, .smooth(seconds: 18.4))
        XCTAssertEqual(smoothSample.statusText, "畅通")
        XCTAssertEqual(smoothSample.formattedDuration, "18.4s")
        XCTAssertEqual(smoothSample.inlineDisplayText, "畅通 · 18.4s")
        XCTAssertEqual(smoothSample.tone, .green)

        let smoothUpper = UpdaterServerHealth.from(averageSeconds: 45.0)
        XCTAssertEqual(smoothUpper, .smooth(seconds: 45.0))
        XCTAssertEqual(smoothUpper.inlineDisplayText, "畅通 · 45.0s")
        XCTAssertEqual(smoothUpper.tone, .green)

        // Slow: 45 < t <= 120
        let slowLower = UpdaterServerHealth.from(averageSeconds: 45.1)
        XCTAssertEqual(slowLower, .slow(seconds: 45.1))
        XCTAssertEqual(slowLower.statusText, "缓慢")
        XCTAssertEqual(slowLower.inlineDisplayText, "缓慢 · 45.1s")
        XCTAssertEqual(slowLower.tone, .amber)

        let slowUpper = UpdaterServerHealth.from(averageSeconds: 120.0)
        XCTAssertEqual(slowUpper, .slow(seconds: 120.0))
        XCTAssertEqual(slowUpper.inlineDisplayText, "缓慢 · 120.0s")
        XCTAssertEqual(slowUpper.tone, .amber)

        // Congested: 120 < t <= 300
        let congestedLower = UpdaterServerHealth.from(averageSeconds: 120.1)
        XCTAssertEqual(congestedLower, .congested(seconds: 120.1))
        XCTAssertEqual(congestedLower.statusText, "拥堵")
        XCTAssertEqual(congestedLower.inlineDisplayText, "拥堵 · 120.1s")
        XCTAssertEqual(congestedLower.tone, .red)

        let congestedUpper = UpdaterServerHealth.from(averageSeconds: 300.0)
        XCTAssertEqual(congestedUpper, .congested(seconds: 300.0))
        XCTAssertEqual(congestedUpper.inlineDisplayText, "拥堵 · 300.0s")
        XCTAssertEqual(congestedUpper.tone, .red)

        // Severe: t > 300
        let severe = UpdaterServerHealth.from(averageSeconds: 300.1)
        XCTAssertEqual(severe, .severe(seconds: 300.1))
        XCTAssertEqual(severe.statusText, "严重拥堵")
        XCTAssertEqual(severe.inlineDisplayText, "严重拥堵 · 300.1s")
        XCTAssertEqual(severe.tone, .red)
    }

    func testServerHealthFromRawString() {
        XCTAssertEqual(UpdaterServerHealth.from(rawString: " 18.42 \n"), .smooth(seconds: 18.42))
        XCTAssertEqual(UpdaterServerHealth.from(rawString: "18.42").inlineDisplayText, "畅通 · 18.4s")
        XCTAssertEqual(UpdaterServerHealth.from(rawString: "0"), .unavailable)
        XCTAssertEqual(UpdaterServerHealth.from(rawString: ""), .unavailable)
        XCTAssertEqual(UpdaterServerHealth.from(rawString: "not-a-number"), .unavailable)
        XCTAssertEqual(UpdaterServerHealth.from(rawString: nil), .unavailable)
    }

    // MARK: - 4. UpdaterUploadProgressState

    func testUploadProgressIdleState() {
        let state = UpdaterUploadProgressState.transition(previous: .idle, rawStatus: [-1, -1])
        XCTAssertEqual(state, .idle)
        XCTAssertTrue(state.isIdle)
        XCTAssertFalse(state.isAnyUploading)
        XCTAssertFalse(state.isDualActive)
        XCTAssertTrue(state.visibleTracks.isEmpty)
    }

    func testSingleGameMaimaiUploadStages() {
        let expectedStages = [
            "认证中",
            "更新玩家信息",
            "更新出勤记录",
            "更新收藏品信息",
            "更新最好成绩",
            "更新最近记录"
        ]
        var state = UpdaterUploadProgressState.idle
        for (code, expectedTitle) in expectedStages.enumerated() {
            state = UpdaterUploadProgressState.transition(previous: state, rawStatus: [-1, code])
            XCTAssertFalse(state.isIdle)
            XCTAssertTrue(state.isAnyUploading)
            XCTAssertFalse(state.isDualActive)
            XCTAssertEqual(state.visibleTracks.count, 1)

            let track = state.maimai
            XCTAssertEqual(track.game, .maimai)
            XCTAssertEqual(track.phase, .uploading(step: code + 1, total: 6, stageTitle: expectedTitle))
            XCTAssertEqual(track.stepCounterText, "\(code + 1)/6")
            XCTAssertEqual(track.fractionCompleted, Double(code + 1) / 6.0, accuracy: 0.0001)
            XCTAssertEqual(state.chunithm.phase, .idle)
        }

        // Verify explicit example [-1, 4] -> 5/6 更新最好成绩
        let step5State = UpdaterUploadProgressState.transition(previous: .idle, rawStatus: [-1, 4])
        XCTAssertEqual(step5State.maimai.phase, .uploading(step: 5, total: 6, stageTitle: "更新最好成绩"))
        XCTAssertEqual(step5State.maimai.stepCounterText, "5/6")
        XCTAssertEqual(step5State.chunithm.phase, .idle)
    }

    func testSingleGameChunithmUploadStages() {
        let expectedStages = [
            "认证中",
            "更新最好成绩",
            "更新最近记录",
            "更新玩家信息",
            "更新出勤记录",
            "更新收藏品信息",
            "更新Rating列表"
        ]
        var state = UpdaterUploadProgressState.idle
        for (code, expectedTitle) in expectedStages.enumerated() {
            state = UpdaterUploadProgressState.transition(previous: state, rawStatus: [code, -1])
            XCTAssertFalse(state.isIdle)
            XCTAssertTrue(state.isAnyUploading)
            XCTAssertFalse(state.isDualActive)
            XCTAssertEqual(state.visibleTracks.count, 1)

            let track = state.chunithm
            XCTAssertEqual(track.game, .chunithm)
            XCTAssertEqual(track.phase, .uploading(step: code + 1, total: 7, stageTitle: expectedTitle))
            XCTAssertEqual(track.stepCounterText, "\(code + 1)/7")
            XCTAssertEqual(track.fractionCompleted, Double(code + 1) / 7.0, accuracy: 0.0001)
            XCTAssertEqual(state.maimai.phase, .idle)
        }

        // Verify explicit example [3, -1] -> 4/7 更新玩家信息
        let step4State = UpdaterUploadProgressState.transition(previous: .idle, rawStatus: [3, -1])
        XCTAssertEqual(step4State.chunithm.phase, .uploading(step: 4, total: 7, stageTitle: "更新玩家信息"))
        XCTAssertEqual(step4State.chunithm.stepCounterText, "4/7")
        XCTAssertEqual(step4State.maimai.phase, .idle)
    }

    func testDualGameConcurrentUploadAndStaggeredCompletion() {
        // Both start concurrently: [3, 4]
        let concurrent = UpdaterUploadProgressState.transition(previous: .idle, rawStatus: [3, 4])
        XCTAssertTrue(concurrent.isDualActive)
        XCTAssertTrue(concurrent.isAnyUploading)
        XCTAssertEqual(concurrent.visibleTracks.map(\.game), [.maimai, .chunithm])
        XCTAssertEqual(concurrent.maimai.phase, .uploading(step: 5, total: 6, stageTitle: "更新最好成绩"))
        XCTAssertEqual(concurrent.chunithm.phase, .uploading(step: 4, total: 7, stageTitle: "更新玩家信息"))

        // Advance to [3, 5]
        let almostMaiDone = UpdaterUploadProgressState.transition(previous: concurrent, rawStatus: [3, 5])
        XCTAssertEqual(almostMaiDone.maimai.phase, .uploading(step: 6, total: 6, stageTitle: "更新最近记录"))
        XCTAssertEqual(almostMaiDone.chunithm.phase, .uploading(step: 4, total: 7, stageTitle: "更新玩家信息"))

        // Maimai completes while Chunithm continues: [4, -1]
        let maiDoneChuContinues = UpdaterUploadProgressState.transition(previous: almostMaiDone, rawStatus: [4, -1])
        XCTAssertTrue(maiDoneChuContinues.isDualActive)
        XCTAssertTrue(maiDoneChuContinues.isAnyUploading)
        XCTAssertEqual(maiDoneChuContinues.maimai.phase, .completed)
        XCTAssertTrue(maiDoneChuContinues.maimai.isCompleted)
        XCTAssertEqual(maiDoneChuContinues.maimai.fractionCompleted, 1.0, accuracy: 0.0001)
        XCTAssertEqual(maiDoneChuContinues.maimai.stageTitle, "上传完成")
        XCTAssertNil(maiDoneChuContinues.maimai.stepCounterText)

        XCTAssertEqual(maiDoneChuContinues.chunithm.phase, .uploading(step: 5, total: 7, stageTitle: "更新出勤记录"))
        XCTAssertEqual(maiDoneChuContinues.chunithm.stepCounterText, "5/7")

        // Both completed: [-1, -1]
        var bothCompleted = UpdaterUploadProgressState.transition(previous: maiDoneChuContinues, rawStatus: [-1, -1])
        XCTAssertTrue(bothCompleted.isDualActive)
        XCTAssertFalse(bothCompleted.isAnyUploading)
        XCTAssertEqual(bothCompleted.maimai.phase, .completed)
        XCTAssertEqual(bothCompleted.chunithm.phase, .completed)

        // Subsequent idle polls keep completed state until explicit reset
        bothCompleted = UpdaterUploadProgressState.transition(previous: bothCompleted, rawStatus: [-1, -1])
        XCTAssertEqual(bothCompleted.maimai.phase, .completed)
        XCTAssertEqual(bothCompleted.chunithm.phase, .completed)

        // Explicit reset returns to idle
        bothCompleted.reset()
        XCTAssertEqual(bothCompleted, .idle)
    }

    func testCompletedTrackClearedWhenNewSingleGameUploadStarts() {
        let finishedMai = UpdaterUploadProgressState(
            maimai: UpdaterUploadTrack(game: .maimai, phase: .completed),
            chunithm: UpdaterUploadTrack(game: .chunithm, phase: .idle)
        )
        let restartedChu = UpdaterUploadProgressState.transition(previous: finishedMai, rawStatus: [0, -1])
        XCTAssertEqual(restartedChu.chunithm.phase, .uploading(step: 1, total: 7, stageTitle: "认证中"))
        XCTAssertEqual(restartedChu.maimai.phase, .idle)
        XCTAssertFalse(restartedChu.isDualActive)
    }

    func testInvalidStatusArraysAndOutOfRangeCodesDoNotCrash() {
        let empty = UpdaterUploadProgressState.transition(previous: .idle, rawStatus: [])
        XCTAssertEqual(empty, .idle)

        let short = UpdaterUploadProgressState.transition(previous: .idle, rawStatus: [0])
        XCTAssertEqual(short, .idle)

        let outOfRange = UpdaterUploadProgressState.transition(previous: .idle, rawStatus: [-5, 99])
        XCTAssertEqual(outOfRange, .idle)

        let uploading = UpdaterUploadProgressState.transition(previous: .idle, rawStatus: [2, 3])
        let malformedLater = UpdaterUploadProgressState.transition(previous: uploading, rawStatus: [0])
        XCTAssertEqual(malformedLater.chunithm.phase, .completed)
        XCTAssertEqual(malformedLater.maimai.phase, .completed)
    }
}
