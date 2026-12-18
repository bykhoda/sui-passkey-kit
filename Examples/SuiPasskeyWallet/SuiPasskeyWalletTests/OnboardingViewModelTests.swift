import SuiPasskeyKit
@testable import SuiPasskeyWallet
import Testing

@MainActor
@Suite("Onboarding view model")
struct OnboardingViewModelTests {
    private let store = InMemoryAccountStore()
    private let routes = OnboardingRoutableSpy()
    private let viewModel: OnboardingViewModel

    init() {
        let authenticator = WalletFixtures.authenticator()
        viewModel = OnboardingViewModel(
            registrar: PasskeyRegistrar(authenticator: authenticator, store: store),
            recoverer: PasskeyAccountRecoverer(authenticator: authenticator, store: store),
            usesSoftwareAuthenticator: true,
            coordinator: routes
        )
    }

    @Test("A blank name creates nothing", arguments: ["", "   ", "\n"])
    func blankName(userName: String) async {
        viewModel.userName = userName

        await viewModel.createAccount()

        #expect(!viewModel.canSubmit)
        #expect(routes.openedAccounts.isEmpty)
        #expect(await store.accounts().isEmpty)
    }

    @Test("Creates and saves an account under the trimmed name, then recovers it after it is forgotten")
    func createAndRecover() async throws {
        viewModel.userName = "  alice "

        await viewModel.createAccount()
        let created = try #require(routes.openedAccounts.first)
        await store.removeAccount(credentialID: created.credentialID)
        await viewModel.recoverAccount()

        #expect(created.userName == "alice")
        #expect(routes.openedAccounts == [created, created])
        #expect(await store.accounts() == [created])
        #expect(viewModel.errorMessage == nil)
        #expect(!viewModel.isWorking)
    }

    @Test("A failure to save the new account stays on onboarding and names its address")
    func createFails() async throws {
        let failingViewModel = OnboardingViewModel(
            registrar: PasskeyRegistrar(authenticator: WalletFixtures.authenticator(), store: FailingAccountStore()),
            recoverer: PasskeyAccountRecoverer(authenticator: WalletFixtures.authenticator(), store: FailingAccountStore()),
            usesSoftwareAuthenticator: true,
            coordinator: routes
        )
        failingViewModel.userName = "alice"

        await failingViewModel.createAccount()

        let message = try #require(failingViewModel.errorMessage)
        #expect(message.contains("0x"))
        #expect(routes.openedAccounts.isEmpty)
        #expect(!failingViewModel.isWorking)
    }

    @Test("Recovering without any passkey ends like a dismissed sheet")
    func recoverWithoutPasskey() async {
        viewModel.userName = "alice"

        await viewModel.recoverAccount()

        #expect(routes.openedAccounts.isEmpty)
        #expect(viewModel.errorMessage == nil)
        #expect(!viewModel.isWorking)
    }
}
