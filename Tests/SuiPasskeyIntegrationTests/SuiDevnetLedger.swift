import Foundation
import SuiPasskeyKit
import Testing

struct SuiDevnetLedger: Sendable {
    struct CoinsDidNotSettle: Error {
        let owner: SuiAddress
        let coins: [SuiCoin]
    }

    struct AliasesDidNotSettle: Error {
        let owner: SuiAddress
        let aliases: [SuiAddress]
    }

    private static let pollAttempts = 20

    let client: SuiGraphQLClient

    static func randomAddress() throws -> SuiAddress {
        let randomBytes = Data((0..<SuiAddress.length).map { _ in UInt8.random(in: .min ... .max) })
        return try #require(SuiAddress(rawValue: randomBytes))
    }

    func coins(of owner: SuiAddress) async throws -> [SuiCoin] {
        try await coins(of: owner) { !$0.isEmpty }
    }

    func coins(of owner: SuiAddress, until isSettled: ([SuiCoin]) -> Bool) async throws -> [SuiCoin] {
        let coins = try await poll(until: isSettled) {
            try await client.suiCoins(owner: owner)
        }
        guard isSettled(coins) else {
            throw CoinsDidNotSettle(owner: owner, coins: coins)
        }
        return coins
    }

    func aliases(of owner: SuiAddress, until isSettled: ([SuiAddress]) -> Bool) async throws -> [SuiAddress] {
        let aliases = try await poll(until: isSettled) {
            try await client.addressAliases(of: owner).aliases
        }
        guard isSettled(aliases) else {
            throw AliasesDidNotSettle(owner: owner, aliases: aliases)
        }
        return aliases
    }

    private func poll<Value>(
        until isSettled: (Value) -> Bool,
        read: () async throws -> Value
    ) async throws -> Value {
        var value = try await read()
        for _ in 1..<Self.pollAttempts where !isSettled(value) {
            try await Task.sleep(for: .seconds(1))
            value = try await read()
        }
        return value
    }
}
