import Foundation

protocol SuiTransactionClient: Sendable {
    func referenceGasPrice() async throws -> UInt64
    func suiCoins(owner: SuiAddress) async throws -> [SuiCoin]
    func simulate(_ transaction: SuiTransactionData) async throws -> SuiTransactionEffects
    func execute(_ transaction: SuiTransactionData, signatures: [Data]) async throws -> SuiTransactionEffects
    func addressAliases(of address: SuiAddress) async throws -> SuiAddressAliases
    func addressAliasStateVersion() async throws -> UInt64
}
