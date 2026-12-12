import Foundation

/// Stores passkey accounts in the Keychain.
public actor KeychainPasskeyAccountStore: PasskeyAccountStore {
    public static let defaultService = "io.github.bykhoda.SuiPasskeyKit"

    private static let itemAccount = "accounts"

    private let service: String
    private let keychain: any KeychainClient
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public init(service: String = KeychainPasskeyAccountStore.defaultService) {
        self.init(service: service, keychain: SystemKeychainClient())
    }

    init(service: String, keychain: any KeychainClient) {
        self.service = service
        self.keychain = keychain
    }

    public func accounts() throws -> [PasskeyAccount] {
        guard let data = try keychain.read(service: service, account: Self.itemAccount) else {
            return []
        }
        return try decoder.decode([PasskeyAccount].self, from: data)
    }

    public func save(_ account: PasskeyAccount) throws {
        var updatedAccounts = try accounts().filter { $0.credentialID != account.credentialID }
        updatedAccounts.append(account)
        try persist(updatedAccounts)
    }

    public func removeAccount(credentialID: Data) throws {
        try persist(accounts().filter { $0.credentialID != credentialID })
    }

    private func persist(_ accounts: [PasskeyAccount]) throws {
        if accounts.isEmpty {
            try keychain.delete(service: service, account: Self.itemAccount)
        } else {
            try keychain.write(encoder.encode(accounts), service: service, account: Self.itemAccount)
        }
    }
}
