import XCTest
import SwiftUI
@testable import chafenqi

final class LoginRedesignTests: XCTestCase {
    func testUsernameRuleMatchesBackendRegex() {
        for ok in ["ab", "a_b-1", String(repeating: "x", count: 32)] { XCTAssertTrue(LoginRegistrationRules.isValidUsername(ok), ok) }
        for bad in ["a", String(repeating: "x", count: 33), "ab c", "用户名", " ab", "a.b"] { XCTAssertFalse(LoginRegistrationRules.isValidUsername(bad), bad) }
    }
    func testPasswordRulesAllowSymbols() {
        let s = { (p: String, r: LoginRegistrationRule) in LoginRegistrationRules.isSatisfied(r, username: "ab", password: p, confirm: p) }
        XCTAssertTrue(s("abcd-1234", .passwordLength)); XCTAssertTrue(s("abcd-1234", .passwordMix))
        XCTAssertFalse(s("abc123", .passwordLength))
        XCTAssertFalse(s("abcdefgh", .passwordMix)); XCTAssertFalse(s("12345678", .passwordMix))
        XCTAssertTrue(s("Xk9-pQ2z-Lm4", .passwordMix))
    }
    func testPasswordsMatchRequiresNonEmptyConfirm() {
        XCTAssertFalse(LoginRegistrationRules.isSatisfied(.passwordsMatch, username: "ab", password: "", confirm: ""))
        XCTAssertFalse(LoginRegistrationRules.isSatisfied(.passwordsMatch, username: "ab", password: "abcd1234", confirm: "abcd123"))
    }
    func testRuleStateTurnsRedOnlyAfterBlur() {
        let st = { (t: Set<LoginField>) in LoginRegistrationRules.state(of: .passwordLength, username: "ab", password: "abc", confirm: "", touched: t) }
        XCTAssertEqual(st([]), .pending)
        XCTAssertEqual(st([.username]), .pending)
        XCTAssertEqual(st([.password]), .violated)
        XCTAssertEqual(LoginRegistrationRules.state(of: .passwordLength, username: "ab", password: "abcdefgh", confirm: "", touched: []), .satisfied)
    }
    func testClassifyAvailability() {
        XCTAssertEqual(LoginUsernameAvailability.classify(statusCode: 200, body: ""), .available)
        XCTAssertEqual(LoginUsernameAvailability.classify(statusCode: 409, body: "该用户名已被占用"), .taken)
        XCTAssertEqual(LoginUsernameAvailability.classify(statusCode: 400, body: "NOT UNIQUE"), .taken)
        XCTAssertEqual(LoginUsernameAvailability.classify(statusCode: 400, body: "用户名格式不合法"), .invalidFormat)
        XCTAssertEqual(LoginUsernameAvailability.classify(statusCode: 502, body: "<html>"), .unknown)
    }
    func testInlineErrorMapping() {
        XCTAssertEqual(LoginInlineError.from(CFQServerError.CredentialsMismatchError), .credentialsMismatch)
        XCTAssertEqual(LoginInlineError.from(CFQServerError.UsernameOccupiedError), .usernameTaken)
        XCTAssertEqual(LoginInlineError.from(CFQServerError.unexpectedStatus(code: 409, message: "该用户名已被占用")), .usernameTaken)
        XCTAssertEqual(LoginInlineError.from(CFQServerError.unexpectedStatus(code: 400, message: "用户名格式不合法")), .usernameInvalid)
        XCTAssertNil(LoginInlineError.from(CFQServerError.unexpectedStatus(code: 502, message: "")))
        XCTAssertNil(LoginInlineError.from(URLError(.notConnectedToInternet)))
        XCTAssertEqual(LoginInlineError.credentialsMismatch.fields, [.username, .password])
        XCTAssertEqual(LoginInlineError.credentialsMismatch.message, "用户名或密码错误，请检查后重试")
        XCTAssertEqual(LoginInlineError.usernameTaken.message, "该用户名已被占用，换一个试试")
        XCTAssertEqual(LoginInlineError.usernameTaken.fields, [.username])
        XCTAssertEqual(LoginInlineError.usernameInvalid.message, "用户名只能用 2–32 位字母、数字、_ 和 -")
        XCTAssertEqual(LoginInlineError.usernameInvalid.fields, [.username])
        XCTAssertNil(LoginInlineError.from(CFQServerError.unexpectedStatus(code: 400, message: "客户端数据错误")))
    }
    func testClassify400WithoutUsernameTextIsUnknown() {
        XCTAssertEqual(LoginUsernameAvailability.classify(statusCode: 400, body: "客户端数据错误，请联系开发者"), .unknown)
        XCTAssertEqual(LoginUsernameAvailability.classify(statusCode: 400, body: "INVALID"), .unknown)
        XCTAssertEqual(LoginUsernameAvailability.classify(statusCode: 400, body: "用户名格式不合法"), .invalidFormat)
    }
    func testLoadProgressFollowsStages() {
        XCTAssertEqual(LoginLoadProgress.fraction(for: "获取游戏与账号数据..."), 0.40, accuracy: 0.001)
        XCTAssertEqual(LoginLoadProgress.fraction(for: "更新本地缓存…"), 0.86, accuracy: 0.001)
        XCTAssertEqual(LoginLoadProgress.fraction(for: "未知阶段"), 0)
        XCTAssertEqual(LoginLoadProgress.displayText(" 关联歌曲信息... "), "关联歌曲信息…")
    }
}

// MARK: - LoginFlowModel

/// Holds one suspended async call so a test can decide when (and with what) it returns.
final class Suspender<T: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<T, Error>?
    var isWaiting: Bool { lock.lock(); defer { lock.unlock() }; return continuation != nil }
    func wait() async throws -> T {
        try await withCheckedThrowingContinuation { c in
            lock.withLock { continuation = c }
        }
    }
    func resume(_ value: T) {
        let c = lock.withLock { () -> CheckedContinuation<T, Error>? in defer { continuation = nil }; return continuation }
        c?.resume(returning: value)
    }
}

final class FakeLoginAuthService: LoginAuthService, @unchecked Sendable {
    private let lock = NSLock()
    private var _login = 0, _register = 0, _availability = 0
    var loginHandler: @Sendable () async throws -> String = { "t" }
    var registerHandler: @Sendable () async throws -> String = { "t" }
    var availabilityHandler: @Sendable () async throws -> LoginUsernameAvailability = { .available }
    var loginCalls: Int { lock.lock(); defer { lock.unlock() }; return _login }
    var registerCalls: Int { lock.lock(); defer { lock.unlock() }; return _register }
    var availabilityCalls: Int { lock.lock(); defer { lock.unlock() }; return _availability }
    var totalCalls: Int { loginCalls + registerCalls + availabilityCalls }

    func login(username: String, password: String) async throws -> String {
        lock.withLock { _login += 1 }
        return try await loginHandler()
    }
    func register(username: String, password: String) async throws -> String {
        lock.withLock { _register += 1 }
        return try await registerHandler()
    }
    func checkAvailability(username: String) async throws -> LoginUsernameAvailability {
        lock.withLock { _availability += 1 }
        return try await availabilityHandler()
    }
}

@MainActor final class FlowHarness {
    let service = FakeLoginAuthService()
    let defaults = UserDefaults(suiteName: "LoginFlowTests-\(UUID().uuidString)")!
    var tokens: [String] = []
    var loads: [(username: String, force: Bool)] = []
    var loadHandler: (Int) async throws -> Void = { _ in }
    var discards = 0
    var model: LoginFlowModel!

    init() {
        model = LoginFlowModel(
            service: service, defaults: defaults,
            setToken: { [unowned self] in self.tokens.append($0) },
            loadAccount: { [unowned self] username, force in
                self.loads.append((username, force))
                try await self.loadHandler(self.loads.count)
            },
            discardSession: { [unowned self] in self.discards += 1 })
    }
}

@MainActor func waitUntil(timeout: Int = 1000, _ condition: () -> Bool, file: StaticString = #filePath, line: UInt = #line) async {
    for _ in 0..<timeout {
        if condition() { return }
        try? await Task.sleep(nanoseconds: 2_000_000)
    }
    XCTFail("condition not met in time", file: file, line: line)
}

extension LoginRedesignTests {
    @MainActor func testLoginSuccessSetsTokenLoadsAndFinishes() async {
        let h = FlowHarness()
        h.service.loginHandler = { "t" }
        await h.model.performLogin(username: "u", password: "abcd1234")
        XCTAssertEqual(h.tokens, ["t"])
        XCTAssertEqual(h.loads.count, 1)
        XCTAssertEqual(h.loads.first?.username, "u")
        XCTAssertEqual(h.loads.first?.force, false)
        XCTAssertEqual(h.model.phase, .finished)
    }

    @MainActor func testMismatchShowsInlineErrorNotToast() async {
        let h = FlowHarness()
        h.service.loginHandler = { throw CFQServerError.CredentialsMismatchError }
        await h.model.performLogin(username: "u", password: "abcd1234")
        XCTAssertEqual(h.model.inlineError, .credentialsMismatch)
        XCTAssertNil(h.model.notice)
        XCTAssertEqual(h.model.phase, .editing)
        XCTAssertTrue(h.loads.isEmpty)
    }

    @MainActor func testNetworkErrorShowsToast() async {
        let h = FlowHarness()
        h.service.loginHandler = { throw URLError(.timedOut) }
        await h.model.performLogin(username: "u", password: "abcd1234")
        XCTAssertNil(h.model.inlineError)
        guard case .toast? = h.model.notice else { return XCTFail("expected toast, got \(String(describing: h.model.notice))") }
        XCTAssertEqual(h.model.phase, .editing)
    }

    @MainActor func testSecondSubmitWhileLoadingIsIgnored() async {
        let h = FlowHarness()
        let gate = Suspender<String>()
        h.service.loginHandler = { try await gate.wait() }
        let first = Task { await h.model.performLogin(username: "u", password: "abcd1234") }
        await waitUntil { gate.isWaiting }
        await h.model.performLogin(username: "u", password: "abcd1234")
        XCTAssertEqual(h.service.loginCalls, 1)
        gate.resume("t")
        await first.value
        XCTAssertEqual(h.model.phase, .finished)
    }

    @MainActor func testCancelledLoginIgnoresLateResult() async {
        let h = FlowHarness()
        let gate = Suspender<String>()
        h.service.loginHandler = { try await gate.wait() }
        let task = Task { await h.model.performLogin(username: "u", password: "abcd1234") }
        await waitUntil { gate.isWaiting }
        h.model.cancel()
        XCTAssertEqual(h.model.phase, .editing)
        gate.resume("t")
        await task.value
        XCTAssertEqual(h.model.phase, .editing)
        XCTAssertTrue(h.tokens.isEmpty)
        XCTAssertNil(h.model.notice)
        XCTAssertNil(h.model.inlineError)
    }

    @MainActor func testSubmitCancelResubmitGoesThroughTaskPath() async {
        let h = FlowHarness()
        let gate1 = Suspender<String>()
        let gate2 = Suspender<String>()
        let service = h.service
        h.service.loginHandler = { service.loginCalls == 1 ? try await gate1.wait() : try await gate2.wait() }
        h.model.submitLogin(username: "u", password: "abcd1234")
        await waitUntil { gate1.isWaiting }
        h.model.submitLogin(username: "u", password: "abcd1234")
        XCTAssertEqual(h.service.loginCalls, 1)
        h.model.cancel()
        h.model.submitLogin(username: "u", password: "abcd1234")
        await waitUntil { gate2.isWaiting }
        XCTAssertEqual(h.service.loginCalls, 2)
        gate1.resume("first")
        try? await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertEqual(h.model.phase, .loading)
        XCTAssertFalse(h.tokens.contains("first"))
        gate2.resume("second")
        await waitUntil { h.model.phase == .finished }
        XCTAssertEqual(h.tokens, ["second"])
    }

    @MainActor func testAssociationErrorRetriesOnceWithForceReload() async {
        let h = FlowHarness()
        h.loadHandler = { n in if n == 1 { throw CFQNUserError.AssociationError(in: ["a"]) } }
        await h.model.performLogin(username: "u", password: "abcd1234")
        XCTAssertEqual(h.loads.map(\.force), [false, true])
        XCTAssertEqual(h.model.phase, .finished)
        XCTAssertFalse(h.defaults.bool(forKey: "shouldForceReload"))
    }

    @MainActor func testAssociationErrorTwiceShowsAlert() async {
        let h = FlowHarness()
        h.loadHandler = { _ in throw CFQNUserError.AssociationError(in: ["a", "b", "a"]) }
        await h.model.performLogin(username: "u", password: "abcd1234")
        XCTAssertEqual(h.model.notice, .associationFailed(["a", "b"]))
        XCTAssertEqual(h.model.phase, .editing)
        XCTAssertEqual(h.loads.count, 2)
    }

    @MainActor func testForceReloadFlagIsHonoredAndCleared() async {
        let h = FlowHarness()
        h.defaults.set(true, forKey: "shouldForceReload")
        await h.model.performLogin(username: "u", password: "abcd1234")
        XCTAssertEqual(h.loads.first?.force, true)
        XCTAssertFalse(h.defaults.bool(forKey: "shouldForceReload"))
    }

    @MainActor func testRegisterTakenStopsBeforeRegister() async {
        let h = FlowHarness()
        h.service.availabilityHandler = { .taken }
        await h.model.performRegister(username: "newuser", password: "abcd1234")
        XCTAssertEqual(h.model.inlineError, .usernameTaken)
        XCTAssertEqual(h.service.registerCalls, 0)
        XCTAssertEqual(h.model.phase, .editing)
    }

    @MainActor func testRegisterWithEmptyTokenFallsBackToLogin() async {
        let h = FlowHarness()
        h.service.registerHandler = { "" }
        h.service.loginHandler = { "t2" }
        await h.model.performRegister(username: "newuser", password: "abcd1234")
        XCTAssertEqual(h.tokens, ["t2"])
        XCTAssertEqual(h.model.phase, .finished)
    }

    @MainActor func testRegisterSuccessUsesReturnedToken() async {
        let h = FlowHarness()
        h.service.registerHandler = { "t3" }
        await h.model.performRegister(username: "newuser", password: "abcd1234")
        XCTAssertEqual(h.service.loginCalls, 0)
        XCTAssertEqual(h.tokens, ["t3"])
    }

    @MainActor func testRegisterRejectedWhenRulesUnmet() async {
        let h = FlowHarness()
        await h.model.performRegister(username: "newuser", password: "abcdefgh")
        XCTAssertEqual(h.service.totalCalls, 0)
        XCTAssertEqual(h.model.phase, .editing)
    }

    @MainActor func testInvalidUsernameSkipsAvailabilityRequest() async {
        let h = FlowHarness()
        await h.model.checkAvailability(username: "ab c")
        XCTAssertEqual(h.model.availability, .invalidFormat)
        XCTAssertEqual(h.service.totalCalls, 0)
    }

    @MainActor func testStaleAvailabilityResultIsDropped() async {
        let h = FlowHarness()
        let gate = Suspender<LoginUsernameAvailability>()
        h.service.availabilityHandler = { try await gate.wait() }
        let task = Task { await h.model.checkAvailability(username: "olduser") }
        await waitUntil { gate.isWaiting }
        h.model.usernameDidChange()
        gate.resume(.taken)
        await task.value
        XCTAssertEqual(h.model.availability, .idle)
        XCTAssertNil(h.model.inlineError)
    }

    @MainActor func testOfflineErrorToastUsesLocalizedDescription() async {
        let h = FlowHarness()
        // URLSession errors carry a localized message; a bare URLError(code) does not, so supply one.
        let offline = URLError(.notConnectedToInternet,
                               userInfo: [NSLocalizedDescriptionKey: "The Internet connection appears to be offline."])
        h.service.loginHandler = { throw offline }
        await h.model.performLogin(username: "u", password: "abcd1234")
        guard case .toast(_, let subtitle)? = h.model.notice else { return XCTFail("expected toast") }
        XCTAssertEqual(subtitle, offline.localizedDescription)
        XCTAssertFalse(subtitle?.contains("NSURLErrorDomain") ?? true)
    }

    @MainActor func testCancelAfterFinishedKeepsFinished() async {
        let h = FlowHarness()
        await h.model.performLogin(username: "u", password: "abcd1234")
        XCTAssertEqual(h.model.phase, .finished)
        h.model.cancel()
        XCTAssertEqual(h.model.phase, .finished)
        XCTAssertEqual(h.discards, 0)
    }

    @MainActor func testRegisterTakenFromRegisterEndpointMarksAvailabilityTaken() async {
        let h = FlowHarness()
        h.service.availabilityHandler = { .available }
        h.service.registerHandler = { throw CFQServerError.UsernameOccupiedError }
        await h.model.performRegister(username: "newuser", password: "abcd1234")
        XCTAssertEqual(h.model.inlineError, .usernameTaken)
        XCTAssertEqual(h.model.availability, .taken)
    }

    @MainActor func testCancelAfterTokenWrittenDiscardsSessionOnce() async {
        let h = FlowHarness()
        let gate = Suspender<Void>()
        h.loadHandler = { _ in try await gate.wait() }
        h.model.submitLogin(username: "u", password: "abcd1234")
        await waitUntil { gate.isWaiting }
        XCTAssertEqual(h.tokens, ["t"])
        h.model.cancel()
        XCTAssertEqual(h.discards, 1)
        h.model.cancel()
        XCTAssertEqual(h.discards, 1)
        gate.resume(())
    }

    @MainActor func testCancelBeforeTokenDoesNotDiscardSession() async {
        let h = FlowHarness()
        let gate = Suspender<String>()
        h.service.loginHandler = { try await gate.wait() }
        h.model.submitLogin(username: "u", password: "abcd1234")
        await waitUntil { gate.isWaiting }
        h.model.cancel()
        XCTAssertEqual(h.discards, 0)
        XCTAssertTrue(h.tokens.isEmpty)
    }

    // MARK: Ambient layout (L12)

    private func home(_ isMaimai: Bool, _ version: Bool, _ dark: Bool) -> HomeNameplateStyle {
        HomeNameplateStyle.resolve(isMaimai: isMaimai, useVersionTheme: version, isDark: dark)
    }

    func testAmbientIdleLayout() {
        let l = LoginAmbientLayout.resolve(phase: .idle, defaultIsMaimai: true, isDark: false, home: home(true, false, false))
        XCTAssertEqual(l.height, 400)
        XCTAssertEqual(l.maimai.center, UnitPoint(x: 0.12, y: 0.04))
        XCTAssertEqual(l.maimai.color, HomeColorStop(red255: 47, green255: 124, blue255: 246, opacity: 0.30))
        XCTAssertEqual(l.chunithm.center, UnitPoint(x: 0.90, y: 0.18))
        XCTAssertEqual(l.maimai.endRadius, 204)
        XCTAssertEqual(l.washFactor, 1.0, accuracy: 0.0001)
        XCTAssertEqual(l.washClearStop, 0.42, accuracy: 0.0001)
    }

    func testAmbientLoadingGrowsPrimaryAndDimsOther() {
        let h = home(false, false, false)
        let l = LoginAmbientLayout.resolve(phase: .loading(progress: 1), defaultIsMaimai: false, isDark: false, home: h)
        XCTAssertEqual(l.chunithm.scaleX, 1.32, accuracy: 0.0001)
        XCTAssertEqual(l.chunithm.scaleY, 1.32, accuracy: 0.0001)
        XCTAssertEqual(l.maimai.opacity, 0.45, accuracy: 0.0001)
        let c = LoginAmbientLayout.resolve(phase: .loading(progress: 2), defaultIsMaimai: false, isDark: false, home: h)
        XCTAssertEqual(c.chunithm.scaleX, 1.32, accuracy: 0.0001)
    }

    func testAmbientSpreadEndsOnHomeColors() {
        for isMaimai in [true, false] { for version in [true, false] { for dark in [true, false] {
            let h = home(isMaimai, version, dark)
            let l = LoginAmbientLayout.resolve(phase: .spread, defaultIsMaimai: isMaimai, isDark: dark, home: h)
            let primary = isMaimai ? l.maimai : l.chunithm
            let secondary = isMaimai ? l.chunithm : l.maimai
            XCTAssertEqual(primary.color, h.ambientPrimary)
            XCTAssertEqual(secondary.color, h.ambientSecondary)
            XCTAssertEqual(l.height, 300)
            XCTAssertEqual(primary.center, UnitPoint(x: 0.42, y: 0.09))
            XCTAssertEqual(primary.scaleX, 1.75, accuracy: 0.0001)
            XCTAssertEqual(primary.scaleY, 0.95, accuracy: 0.0001)
            XCTAssertEqual(l.washFactor, 0.3, accuracy: 0.0001)
            XCTAssertEqual(l.washClearStop, 0.52, accuracy: 0.0001)
        } } }
    }

    func testAmbientSpreadFollowsVersionTheme() {
        let l = LoginAmbientLayout.resolve(phase: .spread, defaultIsMaimai: true, isDark: false, home: home(true, true, false))
        XCTAssertEqual(l.maimai.color, HomeColorStop(red255: 114, green255: 224, blue255: 212, opacity: 0.42))
    }

    func testReducedMotionKeepsIdleGeometryAndSpreadColors() {
        let h = home(true, false, false)
        let idle = LoginAmbientLayout.resolve(phase: .idle, defaultIsMaimai: true, isDark: false, home: h)
        let spread = LoginAmbientLayout.resolve(phase: .spread, defaultIsMaimai: true, isDark: false, home: h)
        let r = spread.keepingGeometry(of: idle)
        XCTAssertEqual(r.height, 400)
        XCTAssertEqual(r.maimai.center, idle.maimai.center)
        XCTAssertEqual(r.maimai.scaleX, 1, accuracy: 0.0001)
        XCTAssertEqual(r.maimai.color, h.ambientPrimary)
        XCTAssertEqual(r.chunithm.color, h.ambientSecondary)
        XCTAssertEqual(r.washClearStop, 0.42, accuracy: 0.0001)
    }
}
