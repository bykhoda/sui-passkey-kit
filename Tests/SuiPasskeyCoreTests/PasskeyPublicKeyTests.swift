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

    @Test("Recovers the key from two assertions", .tags(.conformance))
    func recoversFromTwoAssertions() throws {
        let transaction = try #require(vectors.signing.first { $0.name == "transactionLowS" })
        let personalMessage = try #require(vectors.signing.first { $0.name == "personalMessage" })

        let key = try PasskeyPublicKey(recoveringFrom: transaction.makeAssertion(), personalMessage.makeAssertion())
        let reversedKey = try PasskeyPublicKey(recoveringFrom: personalMessage.makeAssertion(), transaction.makeAssertion())

        #expect(key.compressedRepresentation == vectors.publicKey.compressed)
        #expect(reversedKey == key)
    }

    @Test("Refuses to pick a key from two encodings of one signature", .tags(.security))
    func rejectsRepeatedSignature() throws {
        let lowS = try #require(vectors.signing.first { $0.name == "transactionLowS" })
        let highS = try #require(vectors.signing.first { $0.name == "transactionHighS" })

        #expect(throws: PasskeyError.publicKeyNotRecovered) {
            try PasskeyPublicKey(recoveringFrom: lowS.makeAssertion(), highS.makeAssertion())
        }
        #expect(throws: PasskeyError.publicKeyNotRecovered) {
            try PasskeyPublicKey(recoveringFrom: lowS.makeAssertion(), lowS.makeAssertion())
        }
    }

    @Test("Refuses assertions of different credentials", .tags(.security))
    func rejectsDifferentCredentials() throws {
        let transaction = try #require(vectors.signing.first { $0.name == "transactionLowS" })
        let personalMessage = try #require(vectors.signing.first { $0.name == "personalMessage" })

        #expect(throws: PasskeyError.credentialMismatch) {
            try PasskeyPublicKey(
                recoveringFrom: transaction.makeAssertion(),
                personalMessage.makeAssertion(credentialID: Data([0x01]))
            )
        }
    }

    @Test("Lists the candidates of one assertion", .tags(.conformance), arguments: ConformanceVectors.shared.signing)
    func listsRecoveryCandidates(vector: SigningVector) throws {
        let candidates = try PasskeyPublicKey.recoveryCandidates(from: vector.makeAssertion())

        #expect(Set(candidates.map(\.compressedRepresentation)) == Set(vector.recoveryCandidates))
    }

    @Test("Round-trips through Codable")
    func roundTripsThroughCodable() throws {
        let key = try PasskeyPublicKey(compressedRepresentation: vectors.publicKey.compressed)
        let encoded = try JSONEncoder().encode(key)

        #expect(try JSONDecoder().decode(PasskeyPublicKey.self, from: encoded) == key)
    }
}
