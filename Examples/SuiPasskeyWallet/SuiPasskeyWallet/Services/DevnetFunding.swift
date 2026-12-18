import SuiPasskeyKit

protocol DevnetFunding: Sendable {
    func fund(_ recipient: SuiAddress) async throws
}
