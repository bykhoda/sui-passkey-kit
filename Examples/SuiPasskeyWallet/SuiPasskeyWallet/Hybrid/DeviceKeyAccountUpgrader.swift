import SuiPasskeyKit

@available(iOS 26, *)
struct DeviceKeyAccountUpgrader: AccountUpgrading {
    static var usesSoftwareDeviceKey: Bool {
        #if targetEnvironment(simulator)
        true
        #else
        !SecureEnclaveMLDSA65Signer.isAvailable
        #endif
    }

    private let hybridAccounts: any HybridAccountStoring
    private let keyStore: KeychainMLDSA65KeyStore
    private let signers: HybridSignerFactory
    private let client: SuiGraphQLClient

    init(
        hybridAccounts: any HybridAccountStoring,
        keyStore: KeychainMLDSA65KeyStore,
        signers: HybridSignerFactory,
        client: SuiGraphQLClient
    ) {
        self.hybridAccounts = hybridAccounts
        self.keyStore = keyStore
        self.signers = signers
        self.client = client
    }

    func upgrade(_ account: PasskeyAccount) async throws -> AccountUpgradeResult {
        let hybridAccount = try await savedHybridAccount(for: account)
        let upgrader = try await PasskeyAccountUpgrader(
            passkey: signers.passkeySigner(for: account),
            hybrid: signers.hybridSigner(for: account, hybridAccount: hybridAccount),
            client: client
        )
        do {
            return try await .upgraded(digest: upgrader.upgrade().digest)
        } catch PasskeyAccountUpgradeError.alreadyUpgraded {
            return .alreadyUpgraded
        }
    }

    private func savedHybridAccount(for account: PasskeyAccount) async throws -> HybridAccount {
        if let hybridAccount = try await hybridAccounts.hybridAccount(for: account.address) {
            return hybridAccount
        }
        let hybridAccount = try await HybridAccount(passkeyPublicKey: account.publicKey, devicePublicKey: makeDeviceKey())
        try await hybridAccounts.save(hybridAccount, for: account.address)
        return hybridAccount
    }

    private func makeDeviceKey() async throws -> MLDSA65PublicKey {
        guard Self.usesSoftwareDeviceKey else {
            let signer = try SecureEnclaveMLDSA65Signer()
            try await keyStore.save(signer)
            return signer.publicKey
        }
        let signer = try SoftwareMLDSA65Signer()
        try await keyStore.save(signer)
        return signer.publicKey
    }
}
