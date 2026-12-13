import Foundation
import Security
@testable import SuiPasskeyWallet
import Testing

@Suite("Keychain software key store", .serialized)
struct KeychainSoftwareKeyStoreTests {
    private let service = "io.github.bykhoda.SuiPasskeyWalletTests.\(UUID().uuidString)"
    private let store: KeychainSoftwareKeyStore

    init() {
        store = KeychainSoftwareKeyStore(service: service)
    }

    @Test("Reads back saved keys and lists credentials oldest first")
    func roundTrip() throws {
        defer { removeItems() }
        let first = Data([1]), second = Data([2])

        try store.save(Data(repeating: 0xA, count: 32), credentialID: first)
        try store.save(Data(repeating: 0xB, count: 32), credentialID: second)

        #expect(try store.privateKey(credentialID: second) == Data(repeating: 0xB, count: 32))
        #expect(try store.credentialIDs() == [first, second])
    }

    @Test("Reports nothing for an empty service")
    func emptyService() throws {
        #expect(try store.credentialIDs().isEmpty)
        #expect(try store.privateKey(credentialID: Data([1])) == nil)
    }

    @Test("Refuses to overwrite a credential")
    func duplicateCredential() throws {
        defer { removeItems() }
        try store.save(Data(count: 32), credentialID: Data([1]))

        #expect(throws: KeychainSoftwareKeyStore.Failure.status(errSecDuplicateItem)) {
            try store.save(Data(count: 32), credentialID: Data([1]))
        }
    }

    private func removeItems() {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service]
        SecItemDelete(query as CFDictionary)
    }
}
