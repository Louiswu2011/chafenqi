//
//  CFQRemoteOptions.swift
//  chafenqi
//
//  Created by 刘易斯 on 2024/08/29.
//

import Foundation

class CFQRemoteOptions {
    struct Snapshot: Sendable, Equatable {
        var authToken: String = ""
        var bindQQ: String = ""
        var fishToken: String = ""
        var forwardToFish: Bool = false
        var forwardToLxns: Bool = false
        var rateLimiting: Bool = false
        var maimaiFavList: String = ""
        var chunithmFavList: String = ""
    }

    private enum OptionField: Sendable {
        case bindQQ
        case option(String)
    }

    private static let optionParams = [
        "forwarding_fish",
        "forwarding_lxns",
        "rate_limiting",
        "maimai_fav_list",
        "chunithm_fav_list",
        "fish_token",
    ]

    var authToken: String = ""

    var bindQQ: String = ""
    var fishToken: String = ""
    var forwardToFish: Bool = false
    var forwardToLxns: Bool = false
    var rateLimiting: Bool = false
    var maimaiFavList: String = ""
    var chunithmFavList: String = ""

    init() {}

    init(snapshot: Snapshot) {
        apply(snapshot)
    }

    func apply(_ snapshot: Snapshot) {
        authToken = snapshot.authToken
        bindQQ = snapshot.bindQQ
        fishToken = snapshot.fishToken
        forwardToFish = snapshot.forwardToFish
        forwardToLxns = snapshot.forwardToLxns
        rateLimiting = snapshot.rateLimiting
        maimaiFavList = snapshot.maimaiFavList
        chunithmFavList = snapshot.chunithmFavList
    }

    func sync(authToken: String) async {
        let snapshot = await Self.fetchSnapshot(authToken: authToken)
        apply(snapshot)
    }

    static func fetchSnapshot(
        authToken: String,
        maxConcurrency: Int = 4,
        getBindQQ: @escaping @Sendable (String) async -> String = {
            await CFQUserServer.getBindQQ(authToken: $0)
        },
        fetchOption: @escaping @Sendable (String, String) async -> String = {
            await CFQUserServer.fetchUserOption(authToken: $0, param: $1)
        }
    ) async -> Snapshot {
        let fields: [OptionField] = [.bindQQ] + optionParams.map(OptionField.option)
        let concurrencyLimit = max(1, maxConcurrency)

        return await withTaskGroup(of: (OptionField, String).self) { group in
            var iterator = fields.makeIterator()

            for _ in 0..<concurrencyLimit {
                guard let field = iterator.next() else { break }
                group.addTask {
                    await fetchField(field, authToken: authToken, getBindQQ: getBindQQ, fetchOption: fetchOption)
                }
            }

            var snapshot = Snapshot(authToken: authToken)
            for await (field, value) in group {
                applyField(field, value: value, to: &snapshot)
                if let next = iterator.next() {
                    group.addTask {
                        await fetchField(next, authToken: authToken, getBindQQ: getBindQQ, fetchOption: fetchOption)
                    }
                }
            }
            return snapshot
        }
    }

    private static func fetchField(
        _ field: OptionField,
        authToken: String,
        getBindQQ: @Sendable (String) async -> String,
        fetchOption: @Sendable (String, String) async -> String
    ) async -> (OptionField, String) {
        switch field {
        case .bindQQ:
            return (field, await getBindQQ(authToken))
        case .option(let param):
            return (field, await fetchOption(authToken, param))
        }
    }

    private static func applyField(_ field: OptionField, value: String, to snapshot: inout Snapshot) {
        switch field {
        case .bindQQ:
            snapshot.bindQQ = value
        case .option("forwarding_fish"):
            snapshot.forwardToFish = value == "true"
        case .option("forwarding_lxns"):
            snapshot.forwardToLxns = value == "true"
        case .option("rate_limiting"):
            snapshot.rateLimiting = value == "true"
        case .option("maimai_fav_list"):
            snapshot.maimaiFavList = value
        case .option("chunithm_fav_list"):
            snapshot.chunithmFavList = value
        case .option("fish_token"):
            snapshot.fishToken = value
        case .option:
            break
        }
    }
}
