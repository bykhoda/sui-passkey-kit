import SuiPasskeyKit
@testable import SuiPasskeyWallet
import Testing

@MainActor
@Suite("Onboarding view model")
struct OnboardingViewModelTests {
    private let store = InMemoryAccountStore()
    private let dependencies: WalletDependencies

    init() {
        dependencies = WalletDependencies(
            authenticator: SoftwarePasskeyAuthenticator(
                relyingPartyID: WalletConfiguration.softwareRelyingPartyID,
                keyStore: InMemorySoftwareKeyStore()
            ),
            store: store,
            client: SuiGraphQLClient(network: .devnet),
            faucet: DevnetFundingSpy(),
            explorer: SuiExplorer(network: "devnet"),
            usesSoftwareAuthenticator: true
        )
    }

    @Test("A blank name creates nothing", arguments: ["", "   ", "\n"])
    func blankName(userName: String) async {
        var accounts: [PasskeyAccount] = []
        let viewModel = OnboardingViewModel(dependencies: dependencies) { accounts.append($0) }
        viewModel.userName = userName

        await viewModel.createAccount()

        #expect(!viewModel.canSubmit)
        #expect(accounts.isEmpty)
        #expect(await store.accounts().isEmpty)
    }

    @Test("Creates and saves an account under the trimmed name, then recovers it after it is forgotten")
    func createAndRecover() async throws {
        var accounts: [PasskeyAccount] = []
        let viewModel = OnboardingViewModel(dependencies: dependencies) { accounts.append($0) }
        viewModel.userName = "  alice "

        await viewModel.createAccount()
        let created = try #require(accounts.first)
        await store.removeAccount(credentialID: created.credentialID)
        await viewModel.recoverAccount()

        #expect(created.userName == "alice")
        #expect(accounts == [created, created])
        #expect(await store.accounts() == [created])
        #expect(viewModel.errorMessage == nil)
        #expect(!viewModel.isWorking)
    }

    @Test("Recovering without any passkey ends like a dismissed sheet")
    func recoverWithoutPasskey() async {
        var accounts: [PasskeyAccount] = []
        let viewModel = OnboardingViewModel(dependencies: dependencies) { accounts.append($0) }
        viewModel.userName = "alice"

        await viewModel.recoverAccount()

        #expect(accounts.isEmpty)
        #expect(viewModel.errorMessage == nil)
        #expect(!viewModel.isWorking)
    }
}
