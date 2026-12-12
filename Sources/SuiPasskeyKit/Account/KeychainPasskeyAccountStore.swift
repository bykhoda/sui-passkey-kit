import Foundation
internal import SuiFoundation

/// Stores passkey accounts in the Keychain, one item per credential.
///
/// Every instance with the same service and access group reads and writes the same items, so the Keychain
/// itself is the single source of truth and instances never overwrite each other's accounts.
public actor KeychainPasskeyAccountStore: PasskeyAccountStore {
    /// The Keychain service used when none is given.
    public static let defaultService = "io.github.bykhoda.SuiPasskeyKit"

    private let service: String
    private let keychain: any KeychainClient
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    /// - Parameters:
    ///   - service: The Keychain service that groups the accounts.
    ///   - accessGroup: A Keychain access group to share accounts with app extensions, or `nil` for the app's default group.
    ///   - isSynchronizable: Whether accounts sync through iCloud Keychain. Passkeys sync there too, and a passkey
    ///     without its stored public key cannot sign until the key is recovered, so syncing is the default.
    public init(
        service: String = KeychainPasskeyAccountStore.defaultService,
        accessGroup: String? = nil,
        isSynchronizable: Bool = true
    ) {
        self.init(service: service, keychain: SystemKeychainClient(accessGroup: accessGroup, isSynchronizable: isSynchronizable))
    }

    init(service: String, keychain: any KeychainClient) {
        self.service = service
        self.keychain = keychain
    }

    /// Returns the stored accounts, oldest first.
    ///
    /// - Throws: ``PasskeyAccountStoreError/corruptedAccount(credentialID:)`` for a record that cannot be read,
    ///   or a ``KeychainError``.
    public func accounts() throws -> [PasskeyAccount] {
        try keychain.items(service: service).map(decodeAccount)
    }

    /// Saves `account`, replacing the account stored for the same credential.
    public func save(_ account: PasskeyAccount) throws {
        let record = try encoder.encode(StoredPasskeyAccount(account))
        try keychain.write(record, service: service, account: account.credentialID.base64URLEncodedString())
    }

    /// Removes the account stored for `credentialID`, including a record that can no longer be read.
    public func removeAccount(credentialID: Data) throws {
        try keychain.delete(service: service, account: credentialID.base64URLEncodedString())
    }

    /// Removes every account of this store's service.
    public func removeAllAccounts() throws {
        try keychain.deleteAll(service: service)
    }

    private func decodeAccount(from item: KeychainItem) throws -> PasskeyAccount {
        guard let credentialID = Data(base64URLEncoded: item.account) else {
            throw KeychainError.unexpectedItemData
        }
        do {
            return try decoder.decode(StoredPasskeyAccount.self, from: item.data).account(credentialID: credentialID)
        } catch {
            throw PasskeyAccountStoreError.corruptedAccount(credentialID: credentialID)
        }
    }
}
