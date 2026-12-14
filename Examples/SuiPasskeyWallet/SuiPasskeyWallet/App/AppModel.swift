import Observation
import SuiPasskeyKit

@MainActor
@Observable
final class AppModel {
    enum State: Equatable {
        case loading
        case signedOut
        case signedIn(PasskeyAccount)
    }

    let dependencies: WalletDependencies

    private(set) var state = State.loading
    var errorMessage: String?

    init(dependencies: WalletDependencies) {
        self.dependencies = dependencies
    }

    func load() async {
        do {
            let accounts = try await dependencies.store.accounts()
            state = accounts.last.map(State.signedIn) ?? .signedOut
        } catch {
            errorMessage = ErrorMessage.text(for: error)
            state = .signedOut
        }
    }

    func signIn(_ account: PasskeyAccount) {
        state = .signedIn(account)
    }

    func forget(_ account: PasskeyAccount) async {
        do {
            try await dependencies.store.removeAccount(credentialID: account.credentialID)
            state = .signedOut
        } catch {
            errorMessage = ErrorMessage.text(for: error)
        }
    }
}
