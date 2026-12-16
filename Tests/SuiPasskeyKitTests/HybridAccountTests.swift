import Foundation
import SuiPasskeyKit
import SuiPasskeyTestSupport
import Testing

@Suite("Hybrid account")
struct HybridAccountTests {
    private static let vectors = ConformanceVectors.shared

    @Test("Derives the address of the TS SDK committee without a backup key", .tags(.conformance))
    func derivesAddressWithoutBackup() throws {
        let vector = try Self.multiSig(named: "passkeyAndDevice")

        let account = try HybridAccount(passkeyPublicKey: Self.passkeyKey(), devicePublicKey: Self.mldsa65Key(0))

        #expect(account.address.description == vector.suiAddress)
        #expect(account.committee == (try vector.makePublicKey()))
        #expect(account.backupPublicKey == nil)
    }

    @Test("Derives the address of the TS SDK committee with a backup key", .tags(.conformance))
    func derivesAddressWithBackup() throws {
        let vector = try Self.multiSig(named: "passkeyAndBackup")

        let account = try HybridAccount(
            passkeyPublicKey: Self.passkeyKey(),
            devicePublicKey: Self.mldsa65Key(0),
            backupPublicKey: Self.mldsa65Key(1)
        )

        #expect(account.address.description == vector.suiAddress)
        #expect(account.committee == (try vector.makePublicKey()))
        #expect(account.committee.threshold == 2)
        #expect(account.committee.members.map(\.weight) == [1, 1, 1])
    }

    @Test("Refuses a backup key that is the device key", .tags(.security))
    func refusesBackupEqualToDevice() throws {
        let device = try Self.mldsa65Key(0)

        #expect(throws: PasskeyError.invalidMultiSigPublicKey) {
            try HybridAccount(passkeyPublicKey: Self.passkeyKey(), devicePublicKey: device, backupPublicKey: device)
        }
    }

    @Test("Restores from its encoding", arguments: [false, true])
    func roundTripsThroughCodable(hasBackup: Bool) throws {
        let account = try HybridAccount(
            passkeyPublicKey: Self.passkeyKey(),
            devicePublicKey: Self.mldsa65Key(0),
            backupPublicKey: hasBackup ? Self.mldsa65Key(1) : nil
        )

        let restored = try JSONDecoder().decode(HybridAccount.self, from: JSONEncoder().encode(account))

        #expect(restored == account)
        #expect(restored.address == account.address)
    }

    @Test("Refuses an encoding whose backup key is the device key", .tags(.security))
    func refusesEncodingWithRepeatedKey() throws {
        let device = try Self.mldsa65Key(0)
        let record = [
            "passkeyPublicKey": try Self.passkeyKey().compressedRepresentation.base64EncodedString(),
            "devicePublicKey": device.rawRepresentation.base64EncodedString(),
            "backupPublicKey": device.rawRepresentation.base64EncodedString(),
        ]

        #expect(throws: PasskeyError.invalidMultiSigPublicKey) {
            try JSONDecoder().decode(HybridAccount.self, from: JSONEncoder().encode(record))
        }
    }

    @Test("Refuses an encoding that lost the backup key field", .tags(.security))
    func refusesEncodingWithoutBackupField() throws {
        let record = [
            "passkeyPublicKey": try Self.passkeyKey().compressedRepresentation.base64EncodedString(),
            "devicePublicKey": try Self.mldsa65Key(0).rawRepresentation.base64EncodedString(),
        ]

        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(HybridAccount.self, from: JSONEncoder().encode(record))
        }
    }

    private static func passkeyKey() throws -> PasskeyPublicKey {
        try PasskeyPublicKey(compressedRepresentation: vectors.publicKey.compressed)
    }

    private static func mldsa65Key(_ index: Int) throws -> MLDSA65PublicKey {
        try MLDSA65PublicKey(rawRepresentation: vectors.mldsa65.keys[index].publicKey)
    }

    private static func multiSig(named name: String) throws -> MultiSigVector {
        try #require(vectors.multiSigs.first { $0.name == name })
    }
}
