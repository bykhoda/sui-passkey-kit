import Foundation
import SuiPasskeyKit

/// A working account store that keeps accounts in memory.
public actor InMemoryPasskeyAccountStore: PasskeyAccountStore {
    private var storedAccounts: [PasskeyAccount]

    public init(accounts: [PasskeyAccount] = []) {
        storedAccounts = accounts
    }

    public func accounts() -> [PasskeyAccount] {
        storedAccounts
    }

    public func save(_ account: PasskeyAccount) {
        storedAccounts.removeAll { $0.credentialID == account.credentialID }
        storedAccounts.append(account)
    }

    public func removeAccount(credentialID: Data) {
        storedAccounts.removeAll { $0.credentialID == credentialID }
    }
}
