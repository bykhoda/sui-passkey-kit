import Foundation
import Security
import SuiFoundation
@testable import SuiPasskeyKit
import SuiPasskeyTestSupport
import Testing

@Suite("Keychain account store")
struct KeychainPasskeyAccountStoreTests {
    private static let service = "tests.SuiPasskeyKit"
    private static let otherCredentialID = Data(repeating: 0xAB, count: 16)

    private let vectors = ConformanceVectors.shared
    private let keychain = KeychainClientFake()

    @Test("Starts without accounts")
    func startsEmpty() async throws {
        #expect(try await makeStore().accounts().isEmpty)
    }

    @Test("Keeps a single source of truth across store instances")
    func sharesStateAcrossInstances() async throws {
        let account = try makeAccount()

        try await makeStore().save(account)

        #expect(try await makeStore().accounts() == [account])
    }

    @Test("Saves and removes without reading, so instances cannot overwrite each other's accounts")
    func writesWithoutReading() async throws {
        let first = try makeAccount()
        let second = try makeAccount(credentialID: Self.otherCredentialID)

        try await makeStore().save(first)
        try await makeStore().save(second)
        try await makeStore().removeAccount(credentialID: Self.otherCredentialID)

        #expect(keychain.readCount == 0)
        #expect(try await makeStore().accounts() == [first])
    }

    @Test("Returns accounts in the order they were stored")
    func keepsStorageOrder() async throws {
        let store = makeStore()
        let first = try makeAccount()
        let second = try makeAccount(credentialID: Self.otherCredentialID)

        try await store.save(first)
        try await store.save(second)

        #expect(try await store.accounts() == [first, second])
    }

    @Test("Replaces the account stored for the same credential")
    func replacesAccountWithSameCredential() async throws {
        let store = makeStore()

        try await store.save(makeAccount(userName: "old"))
        try await store.save(makeAccount(userName: "new"))

        #expect(try await store.accounts().map(\.userName) == ["new"])
    }

    @Test("Stores one item per credential, named by its base64url ID, without repeating the ID")
    func storesOneItemPerCredential() async throws {
        try await makeStore().save(makeAccount())

        let item = try #require(keychain.items(forService: Self.service).first)
        let record = try JSONDecoder().decode(StoredPasskeyAccount.self, from: item.data)
        #expect(keychain.items(forService: Self.service).count == 1)
        #expect(item.account == vectors.credentialID.base64URLEncodedString())
        #expect(record.version == StoredPasskeyAccount.currentVersion)
        #expect(record.publicKey == vectors.publicKey.compressed)
    }

    @Test("Removes one account and keeps the others")
    func removesSingleAccount() async throws {
        let store = makeStore()
        let remaining = try makeAccount(credentialID: Self.otherCredentialID)
        try await store.save(makeAccount())
        try await store.save(remaining)

        try await store.removeAccount(credentialID: vectors.credentialID)

        #expect(try await store.accounts() == [remaining])
    }

    @Test("Removes all accounts of its service only")
    func removesAllAccountsOfService() async throws {
        let otherStore = makeStore(service: "tests.OtherApp")
        try await makeStore().save(makeAccount())
        try await otherStore.save(makeAccount())

        try await makeStore().removeAllAccounts()

        #expect(try await makeStore().accounts().isEmpty)
        #expect(try await otherStore.accounts().count == 1)
    }

    @Test("Isolates accounts by service")
    func isolatesAccountsByService() async throws {
        try await makeStore().save(makeAccount())

        #expect(try await makeStore(service: "tests.OtherApp").accounts().isEmpty)
    }

    @Test("Reports the credential of a record that cannot be read", arguments: KeychainPasskeyAccountStoreTests.corruptedRecords)
    func reportsCorruptedRecord(record: Data) async throws {
        let store = makeStore()
        try await store.save(makeAccount(credentialID: Self.otherCredentialID))
        try keychain.write(record, service: Self.service, account: vectors.credentialID.base64URLEncodedString())

        await #expect(throws: PasskeyAccountStoreError.corruptedAccount(credentialID: vectors.credentialID)) {
            try await store.accounts()
        }
    }

    @Test("Recovers from a corrupted record by removing it")
    func recoversByRemovingCorruptedRecord() async throws {
        let store = makeStore()
        let intact = try makeAccount(credentialID: Self.otherCredentialID)
        try await store.save(intact)
        try keychain.write(Data("not json".utf8), service: Self.service, account: vectors.credentialID.base64URLEncodedString())

        try await store.removeAccount(credentialID: vectors.credentialID)

        #expect(try await store.accounts() == [intact])
    }

    @Test("Saving never reads, so a corrupted record cannot block registration")
    func savesDespiteCorruptedRecord() async throws {
        let store = makeStore()
        try keychain.write(Data("not json".utf8), service: Self.service, account: "AAAA")

        try await store.save(makeAccount())

        #expect(keychain.items(forService: Self.service).count == 2)
    }

    @Test("Rejects items that this store did not name")
    func rejectsForeignItemName() async throws {
        try keychain.write(Data(), service: Self.service, account: "not base64url!")

        await #expect(throws: KeychainError.unexpectedItemData) {
            try await makeStore().accounts()
        }
    }

    @Test("Propagates Keychain failures from every operation")
    func propagatesKeychainFailures() async throws {
        let store = makeStore()
        let failure = KeychainError.unexpectedStatus(errSecInteractionNotAllowed)
        keychain.failEveryCall(with: failure)

        await #expect(throws: failure) { try await store.accounts() }
        await #expect(throws: failure) { try await store.save(makeAccount()) }
        await #expect(throws: failure) { try await store.removeAccount(credentialID: vectors.credentialID) }
        await #expect(throws: failure) { try await store.removeAllAccounts() }
    }

    private func makeStore(service: String = Self.service) -> KeychainPasskeyAccountStore {
        KeychainPasskeyAccountStore(service: service, keychain: keychain)
    }

    private func makeAccount(credentialID: Data? = nil, userName: String = "alice") throws -> PasskeyAccount {
        PasskeyAccount(
            credentialID: credentialID ?? vectors.credentialID,
            publicKey: try PasskeyPublicKey(compressedRepresentation: vectors.publicKey.compressed),
            relyingPartyID: vectors.relyingPartyID,
            userName: userName
        )
    }
}

extension KeychainPasskeyAccountStoreTests {
    static let corruptedRecords: [Data] = [
        Data("not json".utf8),
        Data(#"{"version":2,"publicKey":"AA==","relyingPartyID":"example.com","userName":"alice"}"#.utf8),
        Data(#"{"version":1,"publicKey":"AA==","relyingPartyID":"example.com","userName":"alice"}"#.utf8),
    ]
}
