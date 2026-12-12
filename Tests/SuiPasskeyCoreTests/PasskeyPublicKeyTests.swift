import Foundation
@testable import SuiPasskeyCore
import SuiPasskeyTestSupport
import Testing

@Suite("Passkey public key")
struct PasskeyPublicKeyTests {
    private let vectors = ConformanceVectors.shared

    @Test("Compresses the COSE key", .tags(.conformance))
    func compressesCOSEKey() throws {
        var decoder = CBORDecoder(data: vectors.registration.coseKey)
        let key = try PasskeyPublicKey(coseKey: COSEKey(cbor: decoder.decodeValue()))

        #expect(key.compressedRepresentation == vectors.publicKey.compressed)
    }

    @Test("Derives the reference Sui address", .tags(.conformance))
    func derivesSuiAddress() throws {
        let key = try PasskeyPublicKey(compressedRepresentation: vectors.publicKey.compressed)

        #expect(key.suiAddress.description == vectors.publicKey.suiAddress)
        #expect(key.suiAddress.rawValue.count == SuiAddress.length)
    }

    @Test(
        "Rejects encodings that are not compressed curve points",
        arguments: [
            Data(),
            Data([0x02]) + Data(repeating: 0xFF, count: 32),
            Data([0x05]) + ConformanceVectors.shared.publicKey.compressed.dropFirst(),
            ConformanceVectors.shared.publicKey.uncompressed,
        ]
    )
    func rejectsInvalidEncoding(data: Data) {
        #expect(throws: PasskeyError.invalidPublicKey) {
            try PasskeyPublicKey(compressedRepresentation: data)
        }
    }

    @Test("Round-trips through Codable")
    func roundTripsThroughCodable() throws {
        let key = try PasskeyPublicKey(compressedRepresentation: vectors.publicKey.compressed)
        let encoded = try JSONEncoder().encode(key)

        #expect(try JSONDecoder().decode(PasskeyPublicKey.self, from: encoded) == key)
    }
}
