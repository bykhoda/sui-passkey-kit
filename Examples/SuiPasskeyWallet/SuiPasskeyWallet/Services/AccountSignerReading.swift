import SuiPasskeyKit

protocol AccountSignerReading: Sendable {
    func signers(of address: SuiAddress) async throws -> [SuiAddress]
}

extension SuiGraphQLClient: AccountSignerReading {
    func signers(of address: SuiAddress) async throws -> [SuiAddress] {
        try await addressAliases(of: address).aliases
    }
}
