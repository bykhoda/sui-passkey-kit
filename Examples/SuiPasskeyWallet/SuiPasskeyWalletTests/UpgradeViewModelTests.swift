import SuiPasskeyKit
@testable import SuiPasskeyWallet
import Testing

@MainActor
@Suite("Upgrade view model")
struct UpgradeViewModelTests {
    private let routes = UpgradeRoutableSpy()

    private func makeViewModel(account: PasskeyAccount, upgrader: AccountUpgraderSpy) -> UpgradeViewModel {
        UpgradeViewModel(
            account: account,
            upgrader: upgrader,
            explorer: WalletFixtures.explorer,
            usesSoftwareDeviceKey: true,
            coordinator: routes
        )
    }

    @Test("Upgrades the account once, links the last transaction and tells the wallet")
    func upgrades() async throws {
        let account = try await WalletFixtures.account()
        let upgrader = AccountUpgraderSpy(result: .success(.upgraded(digest: "abc")))
        let viewModel = makeViewModel(account: account, upgrader: upgrader)

        await viewModel.upgrade()
        await viewModel.upgrade()

        #expect(await upgrader.upgradedAccounts == [account])
        #expect(viewModel.result == .upgraded(digest: "abc"))
        #expect(viewModel.transactionURL == WalletFixtures.explorer.transactionURL(digest: "abc"))
        #expect(!viewModel.canUpgrade)
        #expect(routes.didUpgradeCount == 1)
    }

    @Test("An account that already moved counts as upgraded")
    func alreadyUpgraded() async throws {
        let viewModel = makeViewModel(
            account: try await WalletFixtures.account(),
            upgrader: AccountUpgraderSpy(result: .success(.alreadyUpgraded))
        )

        await viewModel.upgrade()

        #expect(viewModel.result == .alreadyUpgraded)
        #expect(viewModel.transactionURL == nil)
        #expect(routes.didUpgradeCount == 1)
    }

    @Test("Shows why the upgrade stopped, has the wallet read the account again and lets the upgrade run again")
    func fails() async throws {
        let error = PasskeyAccountUpgradeError.aliasesOutOfDate
        let viewModel = makeViewModel(account: try await WalletFixtures.account(), upgrader: AccountUpgraderSpy(result: .failure(error)))

        await viewModel.upgrade()

        #expect(viewModel.errorMessage == ErrorMessage.text(for: error))
        #expect(viewModel.result == nil)
        #expect(viewModel.canUpgrade)
        #expect(routes.didUpgradeCount == 0)
        #expect(routes.didFailUpgradeCount == 1)
    }

    @Test("A dismissed passkey sheet stops the upgrade without an alert")
    func cancelled() async throws {
        let viewModel = makeViewModel(
            account: try await WalletFixtures.account(),
            upgrader: AccountUpgraderSpy(result: .failure(PasskeyAuthorizationError.cancelled))
        )

        await viewModel.upgrade()

        #expect(viewModel.errorMessage == nil)
        #expect(viewModel.canUpgrade)
    }

    @Test("Closing hands control back to the wallet")
    func close() async throws {
        let viewModel = makeViewModel(
            account: try await WalletFixtures.account(),
            upgrader: AccountUpgraderSpy(result: .success(.alreadyUpgraded))
        )

        viewModel.close()

        #expect(routes.closeUpgradeCount == 1)
    }
}
