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

        coordinator.openSend()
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

    @Test("Closing the wallet hands control back to its parent")
    func closeWallet() async throws {
        var dismissCount = 0
        let coordinator = WalletCoordinator(account: try await WalletFixtures.account(), factory: ModuleFactoryStub()) { dismissCount += 1 }

        coordinator.closeWallet()

        #expect(dismissCount == 1)
    }
}
