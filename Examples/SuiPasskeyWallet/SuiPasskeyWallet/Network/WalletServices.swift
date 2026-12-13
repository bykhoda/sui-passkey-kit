import SuiPasskeyKit

protocol SuiCoinReading: Sendable {
    func suiCoins(owner: SuiAddress) async throws -> [SuiCoin]
}

protocol DevnetFunding: Sendable {
    func fund(_ recipient: SuiAddress) async throws
}

protocol SUITransferring: Sendable {
    func transferSUI(amount: UInt64, to recipient: SuiAddress) async throws -> SuiTransactionEffects
}

extension SuiGraphQLClient: SuiCoinReading {}

extension PasskeyTransactionSender: SUITransferring {}
