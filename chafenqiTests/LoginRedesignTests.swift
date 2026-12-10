import XCTest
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
    }
    func testLoadProgressFollowsStages() {
        XCTAssertEqual(LoginLoadProgress.fraction(for: "获取游戏与账号数据..."), 0.40, accuracy: 0.001)
        XCTAssertEqual(LoginLoadProgress.fraction(for: "更新本地缓存…"), 0.86, accuracy: 0.001)
        XCTAssertEqual(LoginLoadProgress.fraction(for: "未知阶段"), 0)
        XCTAssertEqual(LoginLoadProgress.displayText(" 关联歌曲信息... "), "关联歌曲信息…")
    }
}
