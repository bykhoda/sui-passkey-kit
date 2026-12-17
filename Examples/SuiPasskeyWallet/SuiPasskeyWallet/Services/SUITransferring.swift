import SuiPasskeyKit

protocol SUITransferring: Sendable {
    func transferSUI(amount: UInt64, to recipient: SuiAddress) async throws -> SuiTransactionEffects
}

extension PasskeyTransactionSender: SUITransferring {}
