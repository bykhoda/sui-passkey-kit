import SuiPasskeyKit

protocol AccountUpgrading: Sendable {
    func upgrade(_ account: PasskeyAccount) async throws -> AccountUpgradeResult
}
