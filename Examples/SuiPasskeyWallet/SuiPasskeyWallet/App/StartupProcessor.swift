import SuiPasskeyKit

struct StartupProcessor: Sendable {
    private let store: any PasskeyAccountStore

    init(store: any PasskeyAccountStore) {
        self.store = store
    }

    func signedInAccount() async throws -> PasskeyAccount? {
        try await store.accounts().last
    }
}
