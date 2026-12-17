import SuiPasskeyKit
@testable import SuiPasskeyWallet

@MainActor
final class ModuleFactoryStub: ModuleFactory {
    let store: InMemoryAccountStore
    let coins: SuiCoinReaderStub
    let sender: SUITransferSpy

    init(
        store: InMemoryAccountStore = InMemoryAccountStore(),
        coins: SuiCoinReaderStub = SuiCoinReaderStub(balances: [0]),
        sender: SUITransferSpy = SUITransferSpy(result: .success(WalletFixtures.effects()))
    ) {
        self.store = store
        self.coins = coins
        self.sender = sender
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
            faucet: DevnetFundingSpy(),
            store: store,
            explorer: WalletFixtures.explorer,
            usesSoftwareAuthenticator: true,
            sleep: { _ in },
            coordinator: coordinator
        )
    }

    func makeSendViewModel(account: PasskeyAccount, coordinator: any SendRoutable) -> SendViewModel {
        SendViewModel(sender: sender, explorer: WalletFixtures.explorer, coordinator: coordinator)
    }
}
