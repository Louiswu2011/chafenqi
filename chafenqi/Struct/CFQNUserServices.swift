//
//  CFQNUserServices.swift
//  chafenqi
//

import Foundation

/// Everything `CFQNUser` needs from the network to refresh a user. Injectable so refresh ordering can be tested.
protocol CFQNUserServices: Sendable {
    func checkPremium(token: String) async throws -> Bool
    func premiumExpireTime(token: String) async throws -> TimeInterval
    func fetchMaimai(token: String) async throws -> CFQNUser.Maimai
    func fetchChunithm(token: String) async throws -> CFQNUser.Chunithm
    /// Returns a fresh object instead of mutating a shared one.
    func fetchRemoteOptions(token: String) async -> CFQRemoteOptions
    /// `nil` when the lookup fails.
    func fetchUserId(token: String) async -> Int?
}

struct LiveCFQNUserServices: CFQNUserServices {
    func checkPremium(token: String) async throws -> Bool {
        try await CFQUserServer.checkPremium(authToken: token)
    }

    func premiumExpireTime(token: String) async throws -> TimeInterval {
        try await CFQUserServer.checkPremiumExpireTime(authToken: token)
    }

    func fetchMaimai(token: String) async throws -> CFQNUser.Maimai {
        try await CFQNUser.Maimai(token: token)
    }

    func fetchChunithm(token: String) async throws -> CFQNUser.Chunithm {
        try await CFQNUser.Chunithm(token: token)
    }

    func fetchRemoteOptions(token: String) async -> CFQRemoteOptions {
        let snapshot = await CFQRemoteOptions.fetchSnapshot(authToken: token)
        return CFQRemoteOptions(snapshot: snapshot)
    }

    func fetchUserId(token: String) async -> Int? {
        (try? await CFQUserServer.fetchUserInfo(authToken: token))?.id
    }
}
