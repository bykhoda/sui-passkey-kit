import SuiPasskeyKit

@available(iOS 26, *)
struct HybridSignerFactory: Sendable {
    private let authenticator: any PasskeyAuthenticating
    private let keyStore: KeychainMLDSA65KeyStore

    init(authenticator: any PasskeyAuthenticating, keyStore: KeychainMLDSA65KeyStore) {
        self.authenticator = authenticator
        self.keyStore = keyStore
    }

    func passkeySigner(for account: PasskeyAccount) -> PasskeySigner {
        PasskeySigner(account: account, authenticator: authenticator)
    }

    func hybridSigner(for account: PasskeyAccount, hybridAccount: HybridAccount) async throws -> HybridSigner {
        let deviceKeyAddress = hybridAccount.devicePublicKey.suiAddress
        guard let deviceKey = try await keyStore.signer(for: deviceKeyAddress) else {
            throw MissingDeviceKey(address: deviceKeyAddress)
        }
        return try HybridSigner(
            account: hybridAccount,
            members: [.passkey(passkeySigner(for: account)), .mldsa65(deviceKey)]
        )
    }
}
