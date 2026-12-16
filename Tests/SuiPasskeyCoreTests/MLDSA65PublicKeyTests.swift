import CryptoKit
import Foundation
import SuiPasskeyCore
import SuiPasskeyTestSupport
import Testing

@Suite("ML-DSA-65 public key")
struct MLDSA65PublicKeyTests {
    @Test("Derives the Sui address like the TS SDK", .tags(.conformance), arguments: ConformanceVectors.shared.mldsa65.keys)
    func derivesAddressLikeTypeScript(vector: MLDSA65KeyVector) throws {
        let key = try MLDSA65PublicKey(rawRepresentation: vector.publicKey)

        #expect(key.suiAddress.description == vector.suiAddress)
    }

    @Test("Rejects encodings of another length", arguments: [0, 32, MLDSA65PublicKey.rawLength - 1, MLDSA65PublicKey.rawLength + 1])
    func rejectsEncodingOfAnotherLength(length: Int) {
        #expect(throws: PasskeyError.invalidPublicKey) {
            try MLDSA65PublicKey(rawRepresentation: Data(count: length))
        }
    }

    @Test("Round-trips through Codable")
    func roundTripsThroughCodable() throws {
        let key = try MLDSA65PublicKey(rawRepresentation: ConformanceVectors.shared.mldsa65.keys[0].publicKey)

        let decoded = try JSONDecoder().decode(MLDSA65PublicKey.self, from: JSONEncoder().encode(key))

        #expect(decoded == key)
    }

    @Test("Refuses to decode a key of another length")
    func refusesToDecodeKeyOfAnotherLength() throws {
        let json = try JSONEncoder().encode(Data(count: 32))

        #expect(throws: PasskeyError.invalidPublicKey) {
            try JSONDecoder().decode(MLDSA65PublicKey.self, from: json)
        }
    }

    #if compiler(>=6.2)
    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Accepts the same encodings as CryptoKit", arguments: [UInt8(0x00), 0x5A, 0xFF])
    func acceptsSameEncodingsAsCryptoKit(fill: UInt8) throws {
        let bytes = Data(repeating: fill, count: MLDSA65PublicKey.rawLength)

        _ = try MLDSA65.PublicKey(rawRepresentation: bytes)
        _ = try MLDSA65PublicKey(rawRepresentation: bytes)
    }
    #endif
}
