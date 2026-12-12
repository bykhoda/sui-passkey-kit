import Foundation

/// The source of truth for passkey accounts known to the app.
///
/// A passkey's public key is only returned during registration, so it must be persisted.
public protocol PasskeyAccountStore: Sendable {
    func accounts() async throws -> [PasskeyAccount]
    func save(_ account: PasskeyAccount) async throws
    func removeAccount(credentialID: Data) async throws
}

extension PasskeyAccountStore {
    func persist(_ account: PasskeyAccount) async throws(PasskeyPersistenceError) {
        do {
            try await save(account)
        } catch {
            throw PasskeyPersistenceError(account: account, underlyingError: error)
        }
    }
}
