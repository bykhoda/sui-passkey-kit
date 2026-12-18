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
        signers: any AccountSignerReading = AccountSignerReaderStub(),
        hybridAccounts: InMemoryHybridAccountStore = InMemoryHybridAccountStore(),
        supportsHybridAccounts: Bool = true,
        faucet: DevnetFundingSpy = DevnetFundingSpy(),
        store: any PasskeyAccountStore = InMemoryAccountStore()
    ) -> WalletViewModel {
        WalletViewModel(
            account: account,
            coins: coins,
            signers: signers,
            hybridAccounts: hybridAccounts,
            faucet: faucet,
            store: store,
            explorer: WalletFixtures.explorer,
            usesSoftwareAuthenticator: true,
            supportsHybridAccounts: supportsHybridAccounts,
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

        #expect(await coins.requestCount == 1 + WalletViewModel.pollAttempts)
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

    @Test(
        "A passkey account sends with its passkey and offers the upgrade once it holds gas",
        arguments: [(0, false), (1, true)] as [(UInt64, Bool)]
    )
    func passkeyAccount(balance: UInt64, canUpgrade: Bool) async throws {
        let viewModel = makeViewModel(account: try await WalletFixtures.account(), coins: SuiCoinReaderStub(balances: [balance]))

        await viewModel.refresh()
        viewModel.openSend()
        viewModel.openUpgrade()

        #expect(viewModel.security == .passkey)
        #expect(viewModel.canUpgrade == canUpgrade)
        #expect(routes.sentWith == [nil])
        #expect(routes.openUpgradeCount == 1)
    }

    @available(iOS 26, *)
    @Test("An upgrade that stopped halfway can be finished and still sends with the passkey")
    func upgradeStarted() async throws {
        let account = try await WalletFixtures.account()
        let hybridAccount = try WalletFixtures.hybridAccount(for: account)
        let viewModel = makeViewModel(
            account: account,
            coins: SuiCoinReaderStub(balances: [1]),
            signers: AccountSignerReaderStub(signers: [account.address, hybridAccount.address]),
            hybridAccounts: InMemoryHybridAccountStore(hybridAccounts: [account.address: hybridAccount])
        )

        await viewModel.refresh()
        viewModel.openSend()

        #expect(viewModel.security == .upgradeStarted(hybridAccount))
        #expect(viewModel.canUpgrade)
        #expect(viewModel.canSend)
        #expect(routes.sentWith == [nil])
    }

    @available(iOS 26, *)
    @Test("A hybrid account sends with the passkey and the device key, and offers no upgrade")
    func hybridAccount() async throws {
        let account = try await WalletFixtures.account()
        let hybridAccount = try WalletFixtures.hybridAccount(for: account)
        let viewModel = makeViewModel(
            account: account,
            coins: SuiCoinReaderStub(balances: [1]),
            signers: AccountSignerReaderStub(signers: [hybridAccount.address]),
            hybridAccounts: InMemoryHybridAccountStore(hybridAccounts: [account.address: hybridAccount])
        )

        await viewModel.refresh()
        viewModel.openSend()

        #expect(viewModel.security == .hybrid(hybridAccount))
        #expect(viewModel.canSend)
        #expect(!viewModel.canUpgrade)
        #expect(routes.sentWith == [hybridAccount])
    }

    @available(iOS 26, *)
    @Test("Without hybrid signing a hybrid account cannot send and a passkey account cannot upgrade")
    func withoutHybridSigning() async throws {
        let account = try await WalletFixtures.account()
        let hybridAccount = try WalletFixtures.hybridAccount(for: account)
        let hybrid = makeViewModel(
            account: account,
            coins: SuiCoinReaderStub(balances: [1]),
            signers: AccountSignerReaderStub(signers: [hybridAccount.address]),
            hybridAccounts: InMemoryHybridAccountStore(hybridAccounts: [account.address: hybridAccount]),
            supportsHybridAccounts: false
        )
        let passkey = makeViewModel(account: account, coins: SuiCoinReaderStub(balances: [1]), supportsHybridAccounts: false)

        await hybrid.refresh()
        await passkey.refresh()

        #expect(!hybrid.canSend)
        #expect(passkey.canSend)
        #expect(!passkey.canUpgrade)
    }

    @Test("Reads the balance again after a transfer until the network shows it")
    func refreshAfterTransfer() async throws {
        let coins = SuiCoinReaderStub(balances: [5, 5, 5, 4])
        let viewModel = makeViewModel(account: try await WalletFixtures.account(), coins: coins)
        await viewModel.refresh()

        await viewModel.refreshAfterTransfer()

        #expect(viewModel.balance == SUIAmount(mist: 4))
        #expect(await coins.requestCount == 4)
    }

    @available(iOS 26, *)
    @Test("Reads the account again after the upgrade until the network shows the hybrid account alone")
    func refreshAfterUpgrade() async throws {
        let account = try await WalletFixtures.account()
        let hybridAccount = try WalletFixtures.hybridAccount(for: account)
        let signers = AccountSignerReaderStub(script: [
            [account.address, hybridAccount.address],
            [account.address, hybridAccount.address],
            [hybridAccount.address],
        ])
        let viewModel = makeViewModel(
            account: account,
            coins: SuiCoinReaderStub(balances: [1]),
            signers: signers,
            hybridAccounts: InMemoryHybridAccountStore(hybridAccounts: [account.address: hybridAccount])
        )

        await viewModel.refreshAfterUpgrade()

        #expect(viewModel.security == .hybrid(hybridAccount))
        #expect(await signers.requestCount == 3)
    }

    @Test("Stops reading after every poll when the network never shows the upgrade")
    func upgradeNeverShows() async throws {
        let signers = AccountSignerReaderStub()
        let account = try await WalletFixtures.account()
        let viewModel = makeViewModel(account: account, coins: SuiCoinReaderStub(balances: [1]), signers: signers)

        await viewModel.refreshAfterUpgrade()

        #expect(viewModel.security == .passkey)
        #expect(await signers.requestCount == WalletViewModel.pollAttempts)
        #expect(viewModel.errorMessage == "The upgrade went through, but the network does not show it yet. Pull to refresh in a moment.")
    }

    @Test("A failed signer read still shows the balance, reports the error and blocks sending")
    func signersFail() async throws {
        let viewModel = makeViewModel(
            account: try await WalletFixtures.account(),
            coins: SuiCoinReaderStub(balances: [3]),
            signers: FailingAccountSignerReader()
        )

        await viewModel.refresh()

        #expect(viewModel.balance == SUIAmount(mist: 3))
        #expect(viewModel.security == nil)
        #expect(viewModel.errorMessage == FailingAccountSignerReader.Failure().errorDescription)
        #expect(!viewModel.canSend)
        #expect(!viewModel.canUpgrade)
    }

    @Test("Stops polling after a transfer at the first failed read")
    func transferPollFails() async throws {
        let coins = SuiCoinReaderStub(balances: [5])
        let viewModel = makeViewModel(account: try await WalletFixtures.account(), coins: coins, signers: FailingAccountSignerReader())

        await viewModel.refreshAfterTransfer()

        #expect(await coins.requestCount == 1)
        #expect(viewModel.errorMessage == FailingAccountSignerReader.Failure().errorDescription)
    }

    @Test("Addresses that are neither the passkey nor this device's hybrid account block sending and the upgrade")
    func otherSigners() async throws {
        let account = try await WalletFixtures.account()
        let other = try #require(WalletFixtures.recipient)
        let viewModel = makeViewModel(
            account: account,
            coins: SuiCoinReaderStub(balances: [1]),
            signers: AccountSignerReaderStub(signers: [account.address, other])
        )

        await viewModel.refresh()

        #expect(viewModel.security == .otherSigners([other]))
        #expect(!viewModel.canSend)
        #expect(!viewModel.canUpgrade)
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
