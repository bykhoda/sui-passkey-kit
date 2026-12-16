#if compiler(>=6.2)
import Foundation
import Security
@testable import SuiPasskeyKit
import SuiPasskeyTestSupport
import Testing

@Suite("Keychain ML-DSA-65 key store")
struct KeychainMLDSA65KeyStoreTests {
    private static let service = "tests.SuiPasskeyKit.MLDSA65"
    private static let deviceKey = ConformanceVectors.shared.mldsa65.keys[0]
    private static let backupKey = ConformanceVectors.shared.mldsa65.keys[1]

    private let keychain = KeychainClientFake()

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Finds no key for an address it never stored")
    func findsNoUnknownKey() async throws {
        let address = try #require(SuiAddress(Self.deviceKey.suiAddress))

        #expect(try await makeStore().signer(for: address) == nil)
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Restores a saved software key that still signs")
    func restoresSoftwareKey() async throws {
        let signer = try SoftwareMLDSA65Signer(seedRepresentation: Self.deviceKey.seed)
        try await makeStore().save(signer)

        let restored = try #require(try await makeStore().signer(for: signer.address))
        let signature = try await restored.signTransaction(Data("transaction".utf8))

        #expect(restored.publicKey == signer.publicKey)
        #expect(signature.isValid(for: .transaction(Data("transaction".utf8)), signer: signer.address))
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Stores one item per key, named by its address")
    func storesOneItemPerKey() async throws {
        let signer = try SoftwareMLDSA65Signer(seedRepresentation: Self.deviceKey.seed)
        let store = makeStore()

        try await store.save(signer)
        try await store.save(signer)

        let item = try #require(keychain.items(forService: Self.service).first)
        let record = try JSONDecoder().decode(StoredMLDSA65Key.self, from: item.data)
        #expect(keychain.items(forService: Self.service).count == 1)
        #expect(item.account == Self.deviceKey.suiAddress)
        #expect(record == StoredMLDSA65Key(signer))
        #expect(record.version == StoredMLDSA65Key.currentVersion)
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Removes one key and keeps the others")
    func removesSingleKey() async throws {
        let device = try SoftwareMLDSA65Signer(seedRepresentation: Self.deviceKey.seed)
        let backup = try SoftwareMLDSA65Signer(seedRepresentation: Self.backupKey.seed)
        let store = makeStore()
        try await store.save(device)
        try await store.save(backup)

        try await store.removeKey(for: device.address)

        #expect(try await store.signer(for: device.address) == nil)
        #expect(try await store.signer(for: backup.address)?.publicKey == backup.publicKey)
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Reports a record that cannot be restored", .tags(.security), arguments: try KeychainMLDSA65KeyStoreTests.corruptedRecords())
    func reportsCorruptedRecord(record: CorruptedRecord) async throws {
        let address = try #require(SuiAddress(Self.deviceKey.suiAddress))
        try keychain.write(record.data, service: Self.service, account: address.description)

        await #expect(throws: MLDSA65KeyStoreError.corruptedKey(address: address)) {
            try await makeStore().signer(for: address)
        }
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Propagates Keychain failures from every operation")
    func propagatesKeychainFailures() async throws {
        let signer = try SoftwareMLDSA65Signer(seedRepresentation: Self.deviceKey.seed)
        let failure = KeychainError.unexpectedStatus(errSecInteractionNotAllowed)
        keychain.failEveryCall(with: failure)
        let store = makeStore()

        await #expect(throws: failure) {
            try await store.save(signer)
        }
        await #expect(throws: failure) {
            try await store.signer(for: signer.address)
        }
        await #expect(throws: failure) {
            try await store.removeKey(for: signer.address)
        }
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Keeps keys on this device, out of iCloud Keychain", .tags(.security))
    func keepsKeysOnDevice() async throws {
        let services = KeychainServicesSpy()
        services.answerUpdate(errSecItemNotFound)
        let store = KeychainMLDSA65KeyStore(service: Self.service, accessGroup: nil, services: services)

        try await store.save(SoftwareMLDSA65Signer(seedRepresentation: Self.deviceKey.seed))

        let attributes = try #require(services.additions.first)
        #expect(attributes[kSecAttrSynchronizable as String] as? Bool == false)
        #expect(attributes[kSecAttrAccessible as String] as? String == kSecAttrAccessibleWhenUnlockedThisDeviceOnly as String)
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Restores a saved Secure Enclave key", .enabled(if: SecureEnclaveMLDSA65Signer.isAvailable))
    func restoresSecureEnclaveKey() async throws {
        let signer = try SecureEnclaveMLDSA65Signer(accessControlFlags: [])
        try await makeStore().save(signer)

        let restored = try #require(try await makeStore().signer(for: signer.address))
        let signature = try await restored.signTransaction(Data("transaction".utf8))

        #expect(restored is SecureEnclaveMLDSA65Signer)
        #expect(restored.publicKey == signer.publicKey)
        #expect(signature.isValid(for: .transaction(Data("transaction".utf8)), signer: signer.address))
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test(
        "Refuses a Secure Enclave key stored under another key's address",
        .tags(.security),
        .enabled(if: SecureEnclaveMLDSA65Signer.isAvailable)
    )
    func refusesSecureEnclaveKeyOfAnotherAddress() async throws {
        let expected = try SecureEnclaveMLDSA65Signer(accessControlFlags: [])
        let other = try SecureEnclaveMLDSA65Signer(accessControlFlags: [])
        let record = try JSONEncoder().encode(StoredMLDSA65Key(other))
        try keychain.write(record, service: Self.service, account: expected.address.description)

        await #expect(throws: MLDSA65KeyStoreError.corruptedKey(address: expected.address)) {
            try await makeStore().signer(for: expected.address)
        }
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Passes on what the Secure Enclave says about data it cannot read")
    func passesOnSecureEnclaveError() async throws {
        let address = try #require(SuiAddress(Self.deviceKey.suiAddress))
        let record = try Self.record(version: StoredMLDSA65Key.currentVersion, kind: "secureEnclave", key: Data(count: 40))
        try keychain.write(record, service: Self.service, account: address.description)

        await #expect {
            try await makeStore().signer(for: address)
        } throws: { error in
            !(error is MLDSA65KeyStoreError)
        }
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Replaces a record that cannot be read")
    func replacesCorruptedRecord() async throws {
        let signer = try SoftwareMLDSA65Signer(seedRepresentation: Self.deviceKey.seed)
        try keychain.write(Data("garbage".utf8), service: Self.service, account: signer.address.description)

        try await makeStore().save(signer)

        #expect(try await makeStore().signer(for: signer.address)?.publicKey == signer.publicKey)
        #expect(keychain.items(forService: Self.service).count == 1)
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Removes a record that cannot be read")
    func removesCorruptedRecord() async throws {
        let address = try #require(SuiAddress(Self.deviceKey.suiAddress))
        try keychain.write(Data("garbage".utf8), service: Self.service, account: address.description)

        try await makeStore().removeKey(for: address)

        #expect(try await makeStore().signer(for: address) == nil)
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test(
        "Refuses Secure Enclave data altered to report another key",
        .tags(.security),
        .enabled(if: SecureEnclaveMLDSA65Signer.isAvailable)
    )
    func refusesAlteredSecureEnclaveData() async throws {
        let signer = try SecureEnclaveMLDSA65Signer(accessControlFlags: [])
        var altered = signer.dataRepresentation
        let embeddedKey = try #require(altered.range(of: signer.publicKey.rawRepresentation))
        altered[embeddedKey.lowerBound + 100] ^= 0xFF
        let record = try Self.record(version: StoredMLDSA65Key.currentVersion, kind: "secureEnclave", key: altered)
        try keychain.write(record, service: Self.service, account: signer.address.description)

        await #expect(throws: MLDSA65KeyStoreError.corruptedKey(address: signer.address)) {
            try await makeStore().signer(for: signer.address)
        }
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    private func makeStore() -> KeychainMLDSA65KeyStore {
        KeychainMLDSA65KeyStore(service: Self.service, keychain: keychain)
    }
}

extension KeychainMLDSA65KeyStoreTests {
    struct CorruptedRecord: Sendable, CustomStringConvertible {
        let name: String
        let data: Data

        var description: String {
            name
        }
    }

    static func corruptedRecords() throws -> [CorruptedRecord] {
        [
            CorruptedRecord(name: "not JSON", data: Data("garbage".utf8)),
            CorruptedRecord(name: "future version", data: try record(version: 2, kind: "software", key: deviceKey.seed)),
            CorruptedRecord(name: "unknown kind", data: try record(version: 1, kind: "hardwareToken", key: deviceKey.seed)),
            CorruptedRecord(name: "seed of another length", data: try record(version: 1, kind: "software", key: Data(count: 16))),
            CorruptedRecord(name: "key of another address", data: try record(version: 1, kind: "software", key: backupKey.seed)),
        ]
    }

    private static func record(version: Int, kind: String, key: Data) throws -> Data {
        try JSONSerialization.data(withJSONObject: [
            "version": version,
            "kind": kind,
            "keyRepresentation": key.base64EncodedString(),
        ])
    }
}
#endif
