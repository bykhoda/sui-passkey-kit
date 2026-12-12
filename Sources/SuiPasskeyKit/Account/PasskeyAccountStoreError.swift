import Foundation

/// Errors raised by ``KeychainPasskeyAccountStore`` beyond Keychain Services failures.
public enum PasskeyAccountStoreError: Error, Equatable, Sendable {
    /// The stored record of this credential cannot be read. Remove it with
    /// ``KeychainPasskeyAccountStore/removeAccount(credentialID:)`` to unblock the remaining accounts.
    case corruptedAccount(credentialID: Data)
}
