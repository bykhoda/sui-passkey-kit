import SuiPasskeyKit
@testable import SuiPasskeyWallet
import Testing

@MainActor
@Suite("App coordinator")
struct AppCoordinatorTests {
    private let factory = ModuleFactoryStub()

    private func makeCoordinator(store: any PasskeyAccountStore) -> AppCoordinator {
        AppCoordinator(startupProcessor: StartupProcessor(store: store), factory: factory)
    }

    private func walletCoordinator(of coordinator: AppCoordinator) -> WalletCoordinator? {
        guard case let .wallet(walletCoordinator) = coordinator.viewState else {
            return nil
        }
        return walletCoordinator
    }

    private func isOnboarding(_ coordinator: AppCoordinator) -> Bool {
        guard case .onboarding = coordinator.viewState else {
            return false
        }
        return true
    }

    @Test("Opens onboarding when no account is saved")
    func startsSignedOut() async {
        let coordinator = makeCoordinator(store: factory.store)

        await coordinator.start()

        #expect(isOnboarding(coordinator))
        #expect(coordinator.errorMessage == nil)
    }

    @Test("Opens the wallet of the account saved last")
    func startsSignedIn() async throws {
        let first = try await WalletFixtures.account()
        let last = try await WalletFixtures.account()
        await factory.store.save(first)
        await factory.store.save(last)
        let coordinator = makeCoordinator(store: factory.store)

        await coordinator.start()

        #expect(walletCoordinator(of: coordinator)?.rootViewModel?.account == last)
    }

    @Test("Opens onboarding and shows why when the saved accounts cannot be read")
    func startFails() async {
        let coordinator = makeCoordinator(store: FailingAccountStore())

        await coordinator.start()

        #expect(isOnboarding(coordinator))
        #expect(coordinator.errorMessage == ErrorMessage.text(for: FailingAccountStore.Failure()))
    }

    @Test("Moves from onboarding to the wallet and back when the wallet closes")
    func signsInAndOut() async throws {
        let account = try await WalletFixtures.account()
        let coordinator = makeCoordinator(store: factory.store)
        await coordinator.start()

        coordinator.openWallet(for: account)
        let wallet = try #require(walletCoordinator(of: coordinator))
        wallet.closeWallet()

        #expect(wallet.rootViewModel?.account == account)
        #expect(isOnboarding(coordinator))
    }
}
