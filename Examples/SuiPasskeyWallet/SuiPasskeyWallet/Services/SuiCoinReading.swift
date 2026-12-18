import SuiPasskeyKit

protocol SuiCoinReading: Sendable {
    func suiCoins(owner: SuiAddress) async throws -> [SuiCoin]
}

extension SuiGraphQLClient: SuiCoinReading {}
