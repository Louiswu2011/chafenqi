//
//  UpdaterLogic.swift
//  chafenqi
//
//  Pure state machines and display models for the iOS 17 Updater redesign.
//

import Foundation
import NetworkExtension
import SwiftUI

// MARK: - Game Kind

enum UpdaterGameKind: Equatable, Hashable, Sendable, CaseIterable, Identifiable {
    case maimai
    case chunithm

    var id: Self { self }

    init(mode: Int) {
        self = mode == 0 ? .chunithm : .maimai
    }

    var qrCodeMode: Int {
        switch self {
        case .maimai: return 1
        case .chunithm: return 0
        }
    }

    var displayName: String {
        switch self {
        case .maimai: return "舞萌DX"
        case .chunithm: return "中二节奏"
        }
    }

    var qrCardTitle: String {
        switch self {
        case .maimai: return "舞萌DX 专属传分码"
        case .chunithm: return "中二节奏 专属传分码"
        }
    }

    var theme: SongGameTheme {
        switch self {
        case .maimai: return .maimai
        case .chunithm: return .chunithm
        }
    }
}

// MARK: - Proxy Display State

enum UpdaterProxyDisplayState: Equatable, Hashable, Sendable {
    enum SemanticTone: Equatable, Hashable, Sendable {
        case neutral
        case accent
        case connected
    }

    case disconnected
    case connecting
    case disconnecting
    case connected

    init(status: NEVPNStatus?) {
        switch status {
        case .connected:
            self = .connected
        case .connecting, .reasserting:
            self = .connecting
        case .disconnecting:
            self = .disconnecting
        case .disconnected, .invalid, .none:
            self = .disconnected
        @unknown default:
            self = .disconnected
        }
    }

    var statusText: String {
        switch self {
        case .disconnected: return "未连接"
        case .connecting: return "连接中…"
        case .disconnecting: return "断开中…"
        case .connected: return "已连接"
        }
    }

    var tone: SemanticTone {
        switch self {
        case .disconnected, .disconnecting:
            return .neutral
        case .connecting:
            return .accent
        case .connected:
            return .connected
        }
    }

    var isDisplayedOn: Bool {
        switch self {
        case .connected, .connecting:
            return true
        case .disconnected, .disconnecting:
            return false
        }
    }
}

// MARK: - Shared Copy

enum UpdaterCopy {
    static let linkOpenFailureTitle = "打开链接失败时"
    static let linkOpenFailureTip = "如果开着代理点链接打不开：先关闭代理再点链接，等微信出现风险提示后打开代理，再点「继续访问」。"
    static let wechatOpenFailed = "未能打开微信，请手动打开微信扫一扫"
}

// MARK: - Proxy Phase (profile loading, installation, user-initiated start/stop)

enum UpdaterProxyPhase: Equatable {
    case loading
    case loadFailed(String)
    case notInstalled
    case submitting
    case failed(String)
    case idle(UpdaterProxyDisplayState)

    static func resolve(
        loadState: TunnelProfileLoadState,
        hasManager: Bool,
        status: NEVPNStatus?,
        isSubmitting: Bool,
        lastError: String?
    ) -> UpdaterProxyPhase {
        switch loadState {
        case .loading: return .loading
        case .failed(let message): return .loadFailed(message)
        case .loaded: break
        }
        guard hasManager else { return .notInstalled }
        if isSubmitting { return .submitting }
        if let lastError { return .failed(lastError) }
        return .idle(UpdaterProxyDisplayState(status: status))
    }

    /// Whether a user-initiated start/stop has reached its expected end state.
    static func isSubmissionSettled(starting: Bool, status: NEVPNStatus) -> Bool {
        if starting { return status == .connected }
        return status == .disconnected || status == .invalid
    }
}

// MARK: - Server Health

enum UpdaterServerHealth: Equatable, Hashable, Sendable {
    enum HealthTone: Equatable, Hashable, Sendable {
        case neutral
        case green
        case amber
        case red
    }

    case loading
    case unavailable
    case smooth(seconds: Double)
    case slow(seconds: Double)
    case congested(seconds: Double)
    case severe(seconds: Double)

    static func from(averageSeconds seconds: Double?) -> UpdaterServerHealth {
        guard let seconds, seconds.isFinite, seconds > 0 else {
            return .unavailable
        }
        switch seconds {
        case ...45:
            return .smooth(seconds: seconds)
        case ...120:
            return .slow(seconds: seconds)
        case ...300:
            return .congested(seconds: seconds)
        default:
            return .severe(seconds: seconds)
        }
    }

    static func from(rawString: String?) -> UpdaterServerHealth {
        guard let rawString else { return .unavailable }
        let trimmed = rawString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let parsed = Double(trimmed) else {
            return .unavailable
        }
        return from(averageSeconds: parsed)
    }

    var statusText: String {
        switch self {
        case .loading: return "加载中…"
        case .unavailable: return "暂无数据"
        case .smooth: return "畅通"
        case .slow: return "缓慢"
        case .congested: return "拥堵"
        case .severe: return "严重拥堵"
        }
    }

    var formattedDuration: String? {
        let value: Double
        switch self {
        case .loading, .unavailable:
            return nil
        case .smooth(let s), .slow(let s), .congested(let s), .severe(let s):
            value = s
        }
        return String(format: "%.1fs", locale: Locale(identifier: "en_US_POSIX"), value)
    }

    var inlineDisplayText: String {
        if let formattedDuration {
            return "\(statusText) · \(formattedDuration)"
        }
        return statusText
    }

    var tone: HealthTone {
        switch self {
        case .loading, .unavailable: return .neutral
        case .smooth: return .green
        case .slow: return .amber
        case .congested, .severe: return .red
        }
    }
}

// MARK: - Concurrent Dual-Game Upload Progress State Machine

enum UpdaterUploadTrackPhase: Equatable, Hashable, Sendable {
    case idle
    case uploading(step: Int, total: Int, stageTitle: String)
    case completed
}

struct UpdaterUploadTrack: Equatable, Hashable, Sendable, Identifiable {
    var id: UpdaterGameKind { game }

    let game: UpdaterGameKind
    let phase: UpdaterUploadTrackPhase

    var isActive: Bool {
        phase != .idle
    }

    var isUploading: Bool {
        if case .uploading = phase {
            return true
        }
        return false
    }

    var isCompleted: Bool {
        phase == .completed
    }

    var fractionCompleted: Double {
        switch phase {
        case .idle:
            return 0
        case .uploading(let step, let total, _):
            guard total > 0 else { return 0 }
            return min(max(Double(step) / Double(total), 0), 1)
        case .completed:
            return 1
        }
    }

    var stepCounterText: String? {
        switch phase {
        case .uploading(let step, let total, _):
            return "\(step)/\(total)"
        case .idle, .completed:
            return nil
        }
    }

    var accessibilitySummary: String {
        switch phase {
        case .uploading(let step, let total, let title):
            return "\(game.displayName)，\(title)，第 \(step) 步共 \(total) 步"
        case .completed:
            return "\(game.displayName)，上传完成"
        case .idle:
            return "\(game.displayName)，未开始上传"
        }
    }

    var stageTitle: String {
        switch phase {
        case .idle: return "未开始上传"
        case .uploading(_, _, let title): return title
        case .completed: return "上传完成"
        }
    }
}

struct UpdaterUploadProgressState: Equatable, Hashable, Sendable {
    static let maimaiStages: [String] = [
        "认证中",
        "更新玩家信息",
        "更新出勤记录",
        "更新收藏品信息",
        "更新最好成绩",
        "更新最近记录"
    ]

    static let chunithmStages: [String] = [
        "认证中",
        "更新最好成绩",
        "更新最近记录",
        "更新玩家信息",
        "更新出勤记录",
        "更新收藏品信息",
        "更新Rating列表"
    ]

    var maimai: UpdaterUploadTrack
    var chunithm: UpdaterUploadTrack

    static let idle = UpdaterUploadProgressState(
        maimai: UpdaterUploadTrack(game: .maimai, phase: .idle),
        chunithm: UpdaterUploadTrack(game: .chunithm, phase: .idle)
    )

    var visibleTracks: [UpdaterUploadTrack] {
        [maimai, chunithm].filter { $0.isActive }
    }

    var isIdle: Bool {
        visibleTracks.isEmpty
    }

    var isAnyUploading: Bool {
        maimai.isUploading || chunithm.isUploading
    }

    var isDualActive: Bool {
        visibleTracks.count == 2
    }

    var activeTheme: SongGameTheme? {
        if maimai.isUploading && !chunithm.isUploading {
            return .maimai
        }
        if chunithm.isUploading && !maimai.isUploading {
            return .chunithm
        }
        return nil
    }

    mutating func reset() {
        self = .idle
    }

    static func transition(previous: UpdaterUploadProgressState, rawStatus: [Int]) -> UpdaterUploadProgressState {
        let chuCode = rawStatus.count >= 2 ? rawStatus[0] : -1
        let maiCode = rawStatus.count >= 2 ? rawStatus[1] : -1

        let chuValid = (0..<chunithmStages.count).contains(chuCode)
        let maiValid = (0..<maimaiStages.count).contains(maiCode)

        // When a previous round fully finished and a single game starts a new round, clear the stale completed track.
        let clearStaleCompleted = !previous.isAnyUploading && (chuValid != maiValid)

        let nextMaimaiPhase = transitionPhase(
            previous: clearStaleCompleted && !maiValid ? .idle : previous.maimai.phase,
            code: maiCode,
            stages: maimaiStages
        )
        let nextChunithmPhase = transitionPhase(
            previous: clearStaleCompleted && !chuValid ? .idle : previous.chunithm.phase,
            code: chuCode,
            stages: chunithmStages
        )

        return UpdaterUploadProgressState(
            maimai: UpdaterUploadTrack(game: .maimai, phase: nextMaimaiPhase),
            chunithm: UpdaterUploadTrack(game: .chunithm, phase: nextChunithmPhase)
        )
    }

    private static func transitionPhase(
        previous: UpdaterUploadTrackPhase,
        code: Int,
        stages: [String]
    ) -> UpdaterUploadTrackPhase {
        if (0..<stages.count).contains(code) {
            return .uploading(step: code + 1, total: stages.count, stageTitle: stages[code])
        }
        switch previous {
        case .uploading, .completed:
            return .completed
        case .idle:
            return .idle
        }
    }
}

// MARK: - Cookie Status (per game, independent)

enum UpdaterCookieStatus: Equatable, Sendable {
    case loading
    case hasData
    case noData
    case failed

    init(result: Result<Bool, Error>) {
        switch result {
        case .success(true): self = .hasData
        case .success(false): self = .noData
        case .failure: self = .failed
        }
    }
}

struct UpdaterCookieStatuses: Equatable, Sendable {
    var mai: UpdaterCookieStatus
    var chu: UpdaterCookieStatus

    static let initial = UpdaterCookieStatuses(mai: .loading, chu: .loading)

    /// Loads both games in parallel; a failure on one side never affects the other.
    static func load(
        mai: @escaping @Sendable () async throws -> Bool,
        chu: @escaping @Sendable () async throws -> Bool
    ) async -> UpdaterCookieStatuses {
        async let maiResult = Self.capture(mai)
        async let chuResult = Self.capture(chu)
        let (m, c) = await (maiResult, chuResult)
        return UpdaterCookieStatuses(mai: UpdaterCookieStatus(result: m), chu: UpdaterCookieStatus(result: c))
    }

    private static func capture(_ work: @Sendable () async throws -> Bool) async -> Result<Bool, Error> {
        do { return .success(try await work()) } catch { return .failure(error) }
    }
}

// MARK: - Fish Sync Outcome

enum UpdaterFishSyncOutcome: Equatable, Sendable {
    /// Written and read back with the requested value.
    case confirmed
    /// The write failed or the server reports the old value: roll back.
    case writeFailed
    /// Written, but the read-back failed or was unreadable: keep the local value.
    case unconfirmed

    static func resolve(requested: Bool, writeResult: Result<Bool, Error>, confirmedValue: String) -> UpdaterFishSyncOutcome {
        guard case .success(true) = writeResult else { return .writeFailed }
        let expected = requested ? "true" : "false"
        let other = requested ? "false" : "true"
        if confirmedValue == expected { return .confirmed }
        if confirmedValue == other { return .writeFailed }
        return .unconfirmed
    }

    var rowMessage: String? {
        switch self {
        case .confirmed: return nil
        case .writeFailed: return "同步失败，请重试"
        case .unconfirmed: return "设置已提交，暂未确认"
        }
    }
}

// MARK: - Fish Token Check

enum FishTokenStatus: Equatable, Sendable {
    case valid
    case expired
    /// Network error or non-auth failure: cannot tell.
    case unknown

    init(statusCode: Int?) {
        switch statusCode {
        case 200: self = .valid
        case 401, 403: self = .expired
        default: self = .unknown
        }
    }
}

// MARK: - Semantic Palette

enum UpdaterSemanticPalette {
    static func greenInk(for colorScheme: ColorScheme) -> Color {
        SongRGBColor(hex: colorScheme == .dark ? 0x4CD98A : 0x1E9E5A).swiftUIColor
    }

    static func greenSoftBackground(for colorScheme: ColorScheme) -> Color {
        greenInk(for: colorScheme).opacity(colorScheme == .dark ? 0.20 : 0.14)
    }

    static func copySuccessFill(for colorScheme: ColorScheme) -> Color {
        SongRGBColor(hex: colorScheme == .dark ? 0x4CD98A : 0x18864D).swiftUIColor
    }

    static func copySuccessForeground(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? SongRGBColor.darkInk.swiftUIColor : .white
    }

    static func amberInk(for colorScheme: ColorScheme) -> Color {
        SongRGBColor(hex: colorScheme == .dark ? 0xFFCB57 : 0x8F5300).swiftUIColor
    }

    static func amberSoftBackground(for colorScheme: ColorScheme) -> Color {
        let base = SongRGBColor(hex: colorScheme == .dark ? 0xFFCB57 : 0xF59E0B).swiftUIColor
        return base.opacity(colorScheme == .dark ? 0.18 : 0.15)
    }

    static func redInk(for colorScheme: ColorScheme) -> Color {
        SongRGBColor(hex: colorScheme == .dark ? 0xFF6961 : 0xD92D20).swiftUIColor
    }

    static func healthColor(_ tone: UpdaterServerHealth.HealthTone, for colorScheme: ColorScheme) -> Color {
        switch tone {
        case .neutral: return .secondary
        case .green: return greenInk(for: colorScheme)
        case .amber: return amberInk(for: colorScheme)
        case .red: return redInk(for: colorScheme)
        }
    }
}
