import Foundation
import Security
import SuiPasskeyKit
@testable import SuiPasskeyWallet
import Testing

@Suite("Keychain hybrid account store", .serialized)
struct KeychainHybridAccountStoreTests {
    private let service = "io.github.bykhoda.SuiPasskeyWalletTests.\(UUID().uuidString)"
    private let store: KeychainHybridAccountStore

    init() {
        store = KeychainHybridAccountStore(service: service)
    }

    @available(iOS 26, *)
    @Test("Reads back the hybrid account saved for an account and nothing for another")
    func roundTrip() async throws {
        defer { removeItems() }
        let account = try await WalletFixtures.account()
        let hybridAccount = try WalletFixtures.hybridAccount(for: account)

        let other = try #require(WalletFixtures.recipient)

        try store.save(hybridAccount, for: account.address)

        #expect(try store.hybridAccount(for: account.address) == hybridAccount)
        #expect(try store.hybridAccount(for: other) == nil)
    }

    @available(iOS 26, *)
    @Test("Refuses to replace the hybrid account of an account")
    func duplicate() async throws {
        defer { removeItems() }
        let account = try await WalletFixtures.account()
        try store.save(WalletFixtures.hybridAccount(for: account), for: account.address)

        #expect(throws: KeychainHybridAccountStore.Failure.status(errSecDuplicateItem)) {
            try store.save(WalletFixtures.hybridAccount(for: account), for: account.address)
        }
    }

    private func removeItems() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
        ]
        SecItemDelete(query as CFDictionary)
    }
}
