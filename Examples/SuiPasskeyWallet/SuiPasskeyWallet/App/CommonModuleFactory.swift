import SuiPasskeyKit

@MainActor
struct CommonModuleFactory {
    private let dependencies: WalletDependencies

    init(dependencies: WalletDependencies) {
        self.dependencies = dependencies
    }

    private var supportsHybridAccounts: Bool {
        if #available(iOS 26, *) {
            true
        } else {
            false
        }
    }

    private func sender(for account: PasskeyAccount, hybridAccount: HybridAccount?) -> any SUITransferring {
        if let hybridAccount, #available(iOS 26, *) {
            return HybridSUITransferSender(
                account: account,
                hybridAccount: hybridAccount,
                signers: HybridSignerFactory(authenticator: dependencies.authenticator, keyStore: KeychainMLDSA65KeyStore()),
                client: dependencies.client
            )
        }
        return PasskeyTransactionSender(
            signer: PasskeySigner(account: account, authenticator: dependencies.authenticator),
            client: dependencies.client
        )
    }
}

extension CommonModuleFactory: ModuleFactory {
    func makeOnboardingViewModel(coordinator: any OnboardingRoutable) -> OnboardingViewModel {
        OnboardingViewModel(
            registrar: PasskeyRegistrar(authenticator: dependencies.authenticator, store: dependencies.store),
            recoverer: PasskeyAccountRecoverer(authenticator: dependencies.authenticator, store: dependencies.store),
            usesSoftwareAuthenticator: dependencies.usesSoftwareAuthenticator,
            coordinator: coordinator
        )
    }

    func makeWalletViewModel(account: PasskeyAccount, coordinator: any WalletRoutable) -> WalletViewModel {
        WalletViewModel(
            account: account,
            coins: dependencies.client,
            signers: dependencies.client,
            hybridAccounts: dependencies.hybridAccounts,
            faucet: dependencies.faucet,
            store: dependencies.store,
            explorer: dependencies.explorer,
            usesSoftwareAuthenticator: dependencies.usesSoftwareAuthenticator,
            supportsHybridAccounts: supportsHybridAccounts,
            coordinator: coordinator
        )
    }

    func makeSendViewModel(account: PasskeyAccount, hybridAccount: HybridAccount?, coordinator: any SendRoutable) -> SendViewModel {
        SendViewModel(
            sender: sender(for: account, hybridAccount: hybridAccount),
            explorer: dependencies.explorer,
            coordinator: coordinator
        )
    }

    @available(iOS 26, *)
    func makeUpgradeViewModel(account: PasskeyAccount, coordinator: any UpgradeRoutable) -> UpgradeViewModel {
        let keyStore = KeychainMLDSA65KeyStore()
        return UpgradeViewModel(
            account: account,
            upgrader: DeviceKeyAccountUpgrader(
                hybridAccounts: dependencies.hybridAccounts,
                keyStore: keyStore,
                signers: HybridSignerFactory(authenticator: dependencies.authenticator, keyStore: keyStore),
                client: dependencies.client
            ),
            explorer: dependencies.explorer,
            usesSoftwareDeviceKey: DeviceKeyAccountUpgrader.usesSoftwareDeviceKey,
            coordinator: coordinator
        )
    }
}
