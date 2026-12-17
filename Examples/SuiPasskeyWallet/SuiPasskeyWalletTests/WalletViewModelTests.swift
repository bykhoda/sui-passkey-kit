import SuiPasskeyKit
@testable import SuiPasskeyWallet
import Testing

@MainActor
@Suite("Wallet view model")
struct WalletViewModelTests {
    private let routes = WalletRoutableSpy()

    private func makeViewModel(
        account: PasskeyAccount,
        coins: any SuiCoinReading,
        faucet: DevnetFundingSpy = DevnetFundingSpy(),
        store: any PasskeyAccountStore = InMemoryAccountStore()
    ) -> WalletViewModel {
        WalletViewModel(
            account: account,
            coins: coins,
            faucet: faucet,
            store: store,
            explorer: WalletFixtures.explorer,
            usesSoftwareAuthenticator: true,
            sleep: { _ in },
            coordinator: routes
        )
    }

    @Test("Shows the balance and allows sending only when it is positive", arguments: [(0, false), (1, true)] as [(UInt64, Bool)])
    func refresh(balance: UInt64, canSend: Bool) async throws {
        let viewModel = makeViewModel(account: try await WalletFixtures.account(), coins: SuiCoinReaderStub(balances: [balance]))

        await viewModel.refresh()

        #expect(viewModel.balance == SUIAmount(mist: balance))
        #expect(viewModel.canSend == canSend)
    }

    @Test("Funds the account and stops polling once the balance grows")
    func fundingArrives() async throws {
        let account = try await WalletFixtures.account()
        let coins = SuiCoinReaderStub(balances: [0, 0, 5])
        let faucet = DevnetFundingSpy()
        let viewModel = makeViewModel(account: account, coins: coins, faucet: faucet)

        await viewModel.requestSUI()

        #expect(await faucet.recipients == [account.address])
        #expect(await coins.requestCount == 3)
        #expect(viewModel.balance == SUIAmount(mist: 5))
        #expect(viewModel.errorMessage == nil)
        #expect(!viewModel.isFunding)
    }

    @Test("Says so when the balance has not grown after every poll")
    func fundingDoesNotArrive() async throws {
        let coins = SuiCoinReaderStub(balances: [7])
        let viewModel = makeViewModel(account: try await WalletFixtures.account(), coins: coins)

        await viewModel.requestSUI()

        #expect(await coins.requestCount == 1 + WalletViewModel.fundingPollAttempts)
        #expect(viewModel.errorMessage != nil)
        #expect(!viewModel.isFunding)
    }

    @Test("Shows a faucet refusal without polling")
    func faucetRefuses() async throws {
        let failure = DevnetFaucet.Failure(statusCode: 429, body: "Too many requests")
        let coins = SuiCoinReaderStub(balances: [0])
        let viewModel = makeViewModel(account: try await WalletFixtures.account(), coins: coins, faucet: DevnetFundingSpy(error: failure))

        await viewModel.requestSUI()

        #expect(viewModel.errorMessage == ErrorMessage.text(for: failure))
        #expect(await coins.requestCount == 1)
        #expect(!viewModel.isFunding)
    }

    @Test("Refuses a balance that overflows instead of wrapping it")
    func overflowingBalance() async throws {
        let viewModel = makeViewModel(account: try await WalletFixtures.account(), coins: TwoCoinsStub())

        await viewModel.refresh()

        #expect(viewModel.balance == nil)
        #expect(viewModel.errorMessage == BalanceOverflow().errorDescription)
    }

    @Test("Sending opens the send screen through the coordinator")
    func openSend() async throws {
        let viewModel = makeViewModel(account: try await WalletFixtures.account(), coins: SuiCoinReaderStub(balances: [1]))

        viewModel.openSend()

        #expect(routes.openSendCount == 1)
    }

    @Test("Forgetting removes the account from this device and closes the wallet")
    func forget() async throws {
        let account = try await WalletFixtures.account()
        let store = InMemoryAccountStore()
        await store.save(account)
        let viewModel = makeViewModel(account: account, coins: SuiCoinReaderStub(balances: [0]), store: store)

        await viewModel.forget()

        #expect(await store.accounts().isEmpty)
        #expect(routes.closeWalletCount == 1)
        #expect(viewModel.errorMessage == nil)
    }

    @Test("Keeps the wallet open and shows why when the account cannot be removed")
    func forgetFails() async throws {
        let account = try await WalletFixtures.account()
        let viewModel = makeViewModel(account: account, coins: SuiCoinReaderStub(balances: [0]), store: FailingAccountStore())

        await viewModel.forget()

        #expect(routes.closeWalletCount == 0)
        #expect(viewModel.errorMessage == ErrorMessage.text(for: FailingAccountStore.Failure()))
    }
}

private struct TwoCoinsStub: SuiCoinReading {
    func suiCoins(owner: SuiAddress) async -> [SuiCoin] {
        let coins = await SuiCoinReaderStub(balances: [UInt64.max]).suiCoins(owner: owner)
        return coins + coins
    }
}
