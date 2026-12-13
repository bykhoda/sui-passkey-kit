import Foundation
import SuiPasskeyKit

actor InMemoryAccountStore: PasskeyAccountStore {
    private var storedAccounts: [PasskeyAccount] = []

    func accounts() -> [PasskeyAccount] {
        storedAccounts
    }

    func save(_ account: PasskeyAccount) {
        storedAccounts.removeAll { $0.credentialID == account.credentialID }
        storedAccounts.append(account)
    }

    func removeAccount(credentialID: Data) {
        storedAccounts.removeAll { $0.credentialID == credentialID }
    }
}
