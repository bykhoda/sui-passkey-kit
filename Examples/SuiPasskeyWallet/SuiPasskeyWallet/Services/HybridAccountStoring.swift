import SuiPasskeyKit

protocol HybridAccountStoring: Sendable {
    func hybridAccount(for address: SuiAddress) async throws -> HybridAccount?
    func save(_ hybridAccount: HybridAccount, for address: SuiAddress) async throws
}
