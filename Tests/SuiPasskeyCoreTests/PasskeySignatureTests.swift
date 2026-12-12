import Foundation
import SuiPasskeyCore
import SuiPasskeyTestSupport
import Testing

@Suite("Passkey signature")
struct PasskeySignatureTests {
    static let referenceSerialization = Data(
        base64Encoded: ConformanceVectors.shared.signing[0].serializedSignature
    ) ?? Data()

    static let malformedSerializations: [Data] = [
        Data(),
        Data([0x05]),
        referenceSerialization.replacingByte(at: 0, with: 0x02),
        referenceSerialization.dropLast(),
        referenceSerialization + Data([0x00]),
    ]

    @Test("Round-trips the reference serialization", .tags(.conformance), arguments: ConformanceVectors.shared.signing)
    func roundTripsReferenceSerialization(vector: SigningVector) throws {
        let serialized = try #require(Data(base64Encoded: vector.serializedSignature))
        let signature = try PasskeySignature(serializedRepresentation: serialized)

        #expect(signature.serializedRepresentation == serialized)
        #expect(signature.base64EncodedString == vector.serializedSignature)
        #expect(signature.isValid(for: vector.makeIntentMessage()))
    }

    @Test("Does not authorize a different message", .tags(.security))
    func rejectsDifferentMessage() throws {
        let signature = try PasskeySignature(serializedRepresentation: Self.referenceSerialization)

        #expect(!signature.isValid(for: .transaction(Data("another transaction".utf8))))
    }

    @Test("Rejects malformed serializations", arguments: PasskeySignatureTests.malformedSerializations)
    func rejectsMalformedSerialization(data: Data) {
        #expect(throws: PasskeyError.malformedPasskeySignature) {
            try PasskeySignature(serializedRepresentation: data)
        }
    }
}
