import SuiPasskeyKit
@testable import SuiPasskeyWallet
import Testing

@MainActor
@Suite("Wallet coordinator")
struct WalletCoordinatorTests {
    @Test("Starts with the wallet of its account and no send screen")
    func start() async throws {
        let account = try await WalletFixtures.account()
        let coordinator = WalletCoordinator(account: account, factory: ModuleFactoryStub()) {}

        coordinator.start()

        #expect(coordinator.rootViewModel?.account == account)
        #expect(coordinator.sendViewModel == nil)
    }

    @Test("Opens and closes the send screen")
    func sendScreen() async throws {
        let coordinator = WalletCoordinator(account: try await WalletFixtures.account(), factory: ModuleFactoryStub()) {}
        coordinator.start()

        coordinator.openSend(hybridAccount: nil)
        let opened = coordinator.sendViewModel != nil
        coordinator.closeSend()

        #expect(opened)
        #expect(coordinator.sendViewModel == nil)
    }

    @Test("Refreshes the balance after a transfer")
    func refreshesAfterSending() async throws {
        let factory = ModuleFactoryStub(coins: SuiCoinReaderStub(balances: [5]))
        let coordinator = WalletCoordinator(account: try await WalletFixtures.account(), factory: factory) {}
        coordinator.start()

        await coordinator.didSend()

        #expect(coordinator.rootViewModel?.balance == SUIAmount(mist: 5))
        #expect(await factory.coins.requestCount == 1)
    }

    @available(iOS 26, *)
    @Test("Sends with the hybrid account the wallet passes")
    func hybridSend() async throws {
        let account = try await WalletFixtures.account()
        let hybridAccount = try WalletFixtures.hybridAccount(for: account)
        let factory = ModuleFactoryStub()
        let coordinator = WalletCoordinator(account: account, factory: factory) {}

        coordinator.openSend(hybridAccount: hybridAccount)

        #expect(factory.sendHybridAccounts == [hybridAccount])
    }

    @available(iOS 26, *)
    @Test("Opens and closes the upgrade screen, and reads the account again after the upgrade")
    func upgradeScreen() async throws {
        let account = try await WalletFixtures.account()
        let factory = ModuleFactoryStub(coins: SuiCoinReaderStub(balances: [5]))
        let coordinator = WalletCoordinator(account: account, factory: factory) {}
        coordinator.start()

        coordinator.openUpgrade()
        let opened = coordinator.upgradeViewModel != nil
        await coordinator.didUpgrade()
        coordinator.closeUpgrade()

        #expect(opened)
        #expect(coordinator.upgradeViewModel == nil)
        #expect(coordinator.rootViewModel?.security == .passkey)
        #expect(coordinator.rootViewModel?.balance == SUIAmount(mist: 5))
    }

    @Test("Closing the wallet hands control back to its parent")
    func closeWallet() async throws {
        var dismissCount = 0
        let coordinator = WalletCoordinator(account: try await WalletFixtures.account(), factory: ModuleFactoryStub()) { dismissCount += 1 }

        coordinator.closeWallet()

        #expect(dismissCount == 1)
    }
}
