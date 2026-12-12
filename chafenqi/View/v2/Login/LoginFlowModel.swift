//
//  LoginFlowModel.swift
//  chafenqi
//
//  Submit / register / cancel / retry flow for the redesigned login screen.
//

import Foundation
import SwiftUI

protocol LoginAuthService: Sendable {
    func login(username: String, password: String) async throws -> String
    func register(username: String, password: String) async throws -> String
    func checkAvailability(username: String) async throws -> LoginUsernameAvailability
}

struct LiveLoginAuthService: LoginAuthService {
    func login(username: String, password: String) async throws -> String {
        try await CFQServer.User.auth(username: username, password: password)
    }
    func register(username: String, password: String) async throws -> String {
        try await CFQServer.User.registerAccount(username: username, password: password)
    }
    func checkAvailability(username: String) async throws -> LoginUsernameAvailability {
        try await CFQServer.User.checkUsernameAvailability(username: username)
    }
}

enum LoginFlowPhase: Equatable { case editing, loading, finished }

enum LoginNotice: Equatable {
    case toast(title: String, subtitle: String?)
    case associationFailed([String])
}

@MainActor final class LoginFlowModel: ObservableObject {
    @Published private(set) var phase: LoginFlowPhase = .editing
    @Published private(set) var inlineError: LoginInlineError?
    @Published private(set) var availability: LoginUsernameAvailability = .idle
    /// Local stage text; nil means the view shows `user.loadPrompt`.
    @Published private(set) var stagePrompt: String?
    @Published private(set) var isRetrying = false
    @Published var notice: LoginNotice?

    private static let forceReloadKey = "shouldForceReload"

    private let service: any LoginAuthService
    private let defaults: UserDefaults
    private let setToken: @MainActor (String) -> Void
    private let loadAccount: @MainActor (_ username: String, _ forceReload: Bool) async throws -> Void
    private let discardSession: @MainActor () -> Void

    private var currentTask: Task<Void, Never>?
    /// Bumped by `cancel()`; results from awaits that started under an older value are discarded.
    private var generation = 0
    /// Username of the in-flight availability request; cleared by `usernameDidChange()`.
    private var availabilityUsername: String?
    /// True once this run has written a token via `setToken`; `cancel()` then rolls the session back.
    private var tokenWritten = false

    init(service: any LoginAuthService = LiveLoginAuthService(),
         defaults: UserDefaults = .standard,
         setToken: @escaping @MainActor (String) -> Void,
         loadAccount: @escaping @MainActor (_ username: String, _ forceReload: Bool) async throws -> Void,
         discardSession: @escaping @MainActor () -> Void = {}) {
        self.discardSession = discardSession
        self.service = service
        self.defaults = defaults
        self.setToken = setToken
        self.loadAccount = loadAccount
    }

    // MARK: Submit

    func submitLogin(username: String, password: String) {
        submit { await $0.performLogin(username: username, password: password) }
    }

    func submitRegister(username: String, password: String) {
        submit { await $0.performRegister(username: username, password: password) }
    }

    private func submit(_ work: @escaping @MainActor (LoginFlowModel) async -> Void) {
        guard phase == .editing, currentTask == nil else { return }
        let gen = generation
        currentTask = Task { [weak self] in
            guard let self else { return }
            await work(self)
            if self.generation == gen { self.currentTask = nil }
        }
    }

    func performLogin(username: String, password: String) async {
        guard phase == .editing else { return }
        let gen = begin(prompt: "检查用户名和密码…")
        do {
            let token = try await service.login(username: username, password: password)
            guard gen == generation else { return }
            await loadAfterToken(username: username, token: token, gen: gen)
        } catch {
            guard gen == generation else { return }
            fail(with: error)
        }
    }

    func performRegister(username: String, password: String) async {
        guard phase == .editing else { return }
        let rules: [LoginRegistrationRule] = [.username, .passwordLength, .passwordMix]
        guard rules.allSatisfy({ LoginRegistrationRules.isSatisfied($0, username: username, password: password, confirm: password) }) else { return }
        let gen = begin(prompt: "检查用户名是否可用…")
        await checkAvailability(username: username)
        guard gen == generation else { return }
        switch availability {
        case .taken:
            inlineError = .usernameTaken
            backToEditing()
            return
        case .invalidFormat:
            inlineError = .usernameInvalid
            backToEditing()
            return
        default:
            break // .unknown: let the register endpoint decide
        }
        stagePrompt = "创建账号…"
        do {
            var token = try await service.register(username: username, password: password)
            guard gen == generation else { return }
            if token.isEmpty {
                // Older backends return an empty body on register; log in to obtain the token.
                token = try await service.login(username: username, password: password)
                guard gen == generation else { return }
            }
            await loadAfterToken(username: username, token: token, gen: gen)
        } catch {
            guard gen == generation else { return }
            fail(with: error)
        }
    }

    func cancel() {
        guard phase != .finished else { return }
        currentTask?.cancel()
        currentTask = nil
        generation += 1
        if availability == .checking { availability = .idle }
        availabilityUsername = nil
        if tokenWritten {
            tokenWritten = false
            discardSession()
        }
        backToEditing()
    }

    // MARK: Availability

    func checkAvailability(username: String) async {
        guard LoginRegistrationRules.isValidUsername(username) else {
            availabilityUsername = nil
            availability = .invalidFormat
            return
        }
        let gen = generation
        availability = .checking
        availabilityUsername = username
        let result: LoginUsernameAvailability
        do {
            result = try await service.checkAvailability(username: username)
        } catch {
            result = .unknown
        }
        guard gen == generation, availabilityUsername == username else { return }
        availability = result
        if result == .taken { inlineError = .usernameTaken }
    }

    func usernameDidChange() {
        availabilityUsername = nil
        availability = .idle
        if inlineError == .usernameTaken || inlineError == .usernameInvalid { inlineError = nil }
    }

    func clearInlineError() { inlineError = nil }

    /// True while a request is in flight or the flow has finished (the form is not shown).
    var isBusy: Bool { phase != .editing }

    // MARK: Internals

    private func begin(prompt: String) -> Int {
        phase = .loading
        tokenWritten = false
        inlineError = nil
        isRetrying = false
        stagePrompt = prompt
        return generation
    }

    private func backToEditing() {
        phase = .editing
        stagePrompt = nil
        isRetrying = false
    }

    private static func userFacingDescription(of error: Error) -> String {
        (error as? CFQServerError)?.description ?? error.localizedDescription
    }

    private func fail(with error: Error) {
        if let inline = LoginInlineError.from(error) {
            inlineError = inline
            if inline == .usernameTaken { availability = .taken }
        } else {
            notice = .toast(title: "发生错误", subtitle: Self.userFacingDescription(of: error))
        }
        backToEditing()
    }

    private func loadAfterToken(username: String, token: String, gen: Int) async {
        tokenWritten = true
        setToken(token)
        stagePrompt = nil
        await load(username: username, force: defaults.bool(forKey: Self.forceReloadKey), gen: gen)
    }

    private func load(username: String, force: Bool, gen: Int) async {
        do {
            try await loadAccount(username, force)
            guard gen == generation else { return }
            defaults.set(false, forKey: Self.forceReloadKey)
            phase = .finished
        } catch {
            guard gen == generation else { return }
            switch error {
            case CFQNUserError.AssociationError(let list):
                if !isRetrying {
                    isRetrying = true
                    defaults.set(true, forKey: Self.forceReloadKey)
                    await load(username: username, force: true, gen: gen)
                } else {
                    notice = .associationFailed(list.unique)
                    backToEditing()
                }
            case CFQNUserError.StaleRequest:
                backToEditing()
            case CFQNUserError.LoadingError(let cause, _):
                notice = .toast(title: "网络连接错误", subtitle: cause)
                backToEditing()
            default:
                notice = .toast(title: "加载错误", subtitle: Self.userFacingDescription(of: error))
                backToEditing()
            }
        }
    }
}
