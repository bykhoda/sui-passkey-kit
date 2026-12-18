import SuiPasskeyKit

@MainActor
struct CommonModuleFactory {
    private let dependencies: WalletDependencies

    init(dependencies: WalletDependencies) {
        self.dependencies = dependencies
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
            faucet: dependencies.faucet,
            store: dependencies.store,
            explorer: dependencies.explorer,
            usesSoftwareAuthenticator: dependencies.usesSoftwareAuthenticator,
            coordinator: coordinator
        )
    }

    func makeSendViewModel(account: PasskeyAccount, coordinator: any SendRoutable) -> SendViewModel {
        SendViewModel(
            sender: PasskeyTransactionSender(
                signer: PasskeySigner(account: account, authenticator: dependencies.authenticator),
                client: dependencies.client
            ),
            explorer: dependencies.explorer,
            coordinator: coordinator
        )
    }
}
