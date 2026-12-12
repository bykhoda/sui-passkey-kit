import Foundation
@testable import SuiPasskeyKit
import SuiPasskeyTestSupport
import Testing

@Suite("Keychain account store")
struct KeychainPasskeyAccountStoreTests {
    private static let service = "tests.SuiPasskeyKit"

    private let vectors = ConformanceVectors.shared

    @Test("Starts without accounts")
    func startsEmpty() async throws {
        let store = KeychainPasskeyAccountStore(service: Self.service, keychain: KeychainClientFake())

        #expect(try await store.accounts().isEmpty)
    }

    @Test("Keeps a single source of truth across store instances")
    func sharesStateAcrossInstances() async throws {
        let keychain = KeychainClientFake()
        let account = try makeAccount(userName: "danila")

        try await KeychainPasskeyAccountStore(service: Self.service, keychain: keychain).save(account)

        let reopenedStore = KeychainPasskeyAccountStore(service: Self.service, keychain: keychain)
        #expect(try await reopenedStore.accounts() == [account])
    }

    @Test("Replaces an account registered with the same credential")
    func replacesAccountWithSameCredential() async throws {
        let store = KeychainPasskeyAccountStore(service: Self.service, keychain: KeychainClientFake())

        try await store.save(makeAccount(userName: "old"))
        try await store.save(makeAccount(userName: "new"))

        #expect(try await store.accounts().map(\.userName) == ["new"])
    }

    @Test("Deletes the Keychain item once the last account is removed")
    func deletesItemWhenEmpty() async throws {
        let keychain = KeychainClientFake()
        let store = KeychainPasskeyAccountStore(service: Self.service, keychain: keychain)

        try await store.save(makeAccount(userName: "danila"))
        try await store.removeAccount(credentialID: vectors.credentialID)

        #expect(try await store.accounts().isEmpty)
        #expect(keychain.storedItemCount == 0)
    }

    @Test("Isolates accounts by service")
    func isolatesAccountsByService() async throws {
        let keychain = KeychainClientFake()

        try await KeychainPasskeyAccountStore(service: Self.service, keychain: keychain).save(makeAccount(userName: "danila"))

        let otherStore = KeychainPasskeyAccountStore(service: "tests.OtherApp", keychain: keychain)
        #expect(try await otherStore.accounts().isEmpty)
    }

    @Test("Surfaces corrupted Keychain data instead of dropping accounts")
    func surfacesCorruptedData() async {
        let key = KeychainClientFake.key(service: Self.service, account: "accounts")
        let keychain = KeychainClientFake(items: [key: Data("not json".utf8)])
        let store = KeychainPasskeyAccountStore(service: Self.service, keychain: keychain)

        await #expect(throws: DecodingError.self) {
            try await store.accounts()
        }
    }

    private func makeAccount(userName: String) throws -> PasskeyAccount {
        PasskeyAccount(
            credentialID: vectors.credentialID,
            publicKey: try PasskeyPublicKey(compressedRepresentation: vectors.publicKey.compressed),
            relyingPartyID: vectors.relyingPartyID,
            userName: userName
        )
    }
}
