import Foundation
import SuiPasskeyKit
import Testing

struct SuiDevnetLedger: Sendable {
    struct CoinsDidNotSettle: Error {
        let owner: SuiAddress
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
        for _ in 0..<Self.pollAttempts {
            let coins = try await client.suiCoins(owner: owner)
            if isSettled(coins) {
                return coins
            }
            try await Task.sleep(for: .seconds(1))
        }
        throw CoinsDidNotSettle(owner: owner)
    }
}
