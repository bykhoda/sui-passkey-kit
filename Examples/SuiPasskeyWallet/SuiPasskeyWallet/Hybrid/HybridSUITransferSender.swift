import SuiPasskeyKit

@available(iOS 26, *)
struct HybridSUITransferSender: SUITransferring {
    private let account: PasskeyAccount
    private let hybridAccount: HybridAccount
    private let signers: HybridSignerFactory
    private let client: SuiGraphQLClient

    init(account: PasskeyAccount, hybridAccount: HybridAccount, signers: HybridSignerFactory, client: SuiGraphQLClient) {
        self.account = account
        self.hybridAccount = hybridAccount
        self.signers = signers
        self.client = client
    }

    func transferSUI(amount: UInt64, to recipient: SuiAddress) async throws -> SuiTransactionEffects {
        let signer = try await signers.hybridSigner(for: account, hybridAccount: hybridAccount)
        let sender = PasskeyTransactionSender(signer: signer, account: account.address, client: client)
        return try await sender.transferSUI(amount: amount, to: recipient)
    }
}
