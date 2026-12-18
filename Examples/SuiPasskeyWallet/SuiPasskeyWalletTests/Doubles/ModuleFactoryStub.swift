import SuiPasskeyKit
@testable import SuiPasskeyWallet

@MainActor
final class ModuleFactoryStub: ModuleFactory {
    let store: InMemoryAccountStore
    let coins: SuiCoinReaderStub
    let signers: AccountSignerReaderStub
    let hybridAccounts: InMemoryHybridAccountStore
    let sender: SUITransferSpy
    let upgrader: AccountUpgraderSpy

    private(set) var sendHybridAccounts: [HybridAccount?] = []

    init(
        store: InMemoryAccountStore = InMemoryAccountStore(),
        coins: SuiCoinReaderStub = SuiCoinReaderStub(balances: [0]),
        signers: AccountSignerReaderStub = AccountSignerReaderStub(),
        hybridAccounts: InMemoryHybridAccountStore = InMemoryHybridAccountStore(),
        sender: SUITransferSpy = SUITransferSpy(result: .success(WalletFixtures.effects())),
        upgrader: AccountUpgraderSpy = AccountUpgraderSpy(result: .success(.upgraded(digest: "digest")))
    ) {
        self.store = store
        self.coins = coins
        self.signers = signers
        self.hybridAccounts = hybridAccounts
        self.sender = sender
        self.upgrader = upgrader
    }

    func makeOnboardingViewModel(coordinator: any OnboardingRoutable) -> OnboardingViewModel {
        let authenticator = WalletFixtures.authenticator()
        return OnboardingViewModel(
            registrar: PasskeyRegistrar(authenticator: authenticator, store: store),
            recoverer: PasskeyAccountRecoverer(authenticator: authenticator, store: store),
            usesSoftwareAuthenticator: true,
            coordinator: coordinator
        )
    }

    func makeWalletViewModel(account: PasskeyAccount, coordinator: any WalletRoutable) -> WalletViewModel {
        WalletViewModel(
            account: account,
            coins: coins,
            signers: signers,
            hybridAccounts: hybridAccounts,
            faucet: DevnetFundingSpy(),
            store: store,
            explorer: WalletFixtures.explorer,
            usesSoftwareAuthenticator: true,
            supportsHybridAccounts: true,
            sleep: { _ in },
            coordinator: coordinator
        )
    }

    func makeSendViewModel(account: PasskeyAccount, hybridAccount: HybridAccount?, coordinator: any SendRoutable) -> SendViewModel {
        sendHybridAccounts.append(hybridAccount)
        return SendViewModel(sender: sender, explorer: WalletFixtures.explorer, coordinator: coordinator)
    }

    func makeUpgradeViewModel(account: PasskeyAccount, coordinator: any UpgradeRoutable) -> UpgradeViewModel {
        UpgradeViewModel(
            account: account,
            upgrader: upgrader,
            explorer: WalletFixtures.explorer,
            usesSoftwareDeviceKey: true,
            coordinator: coordinator
        )
    }
}
