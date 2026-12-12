import CryptoKit
import Foundation
import SuiFoundation
import SuiPasskeyCore
import SuiPasskeyTestSupport
import Testing

@Suite("Passkey signature")
struct PasskeySignatureTests {
    private static let vectors = ConformanceVectors.shared
    private static let reference = vectors.signing[0]
    private static let referenceSerialization = Data(base64Encoded: reference.serializedSignature) ?? Data()
    private static let compressedKey = vectors.publicKey.compressed

    @Test("Round-trips the reference serialization", .tags(.conformance), arguments: ConformanceVectors.shared.signing)
    func roundTripsReferenceSerialization(vector: SigningVector) throws {
        let serialized = try #require(Data(base64Encoded: vector.serializedSignature))
        let signature = try PasskeySignature(serializedRepresentation: serialized)

        #expect(signature.serializedRepresentation == serialized)
        #expect(signature.base64EncodedString() == vector.serializedSignature)
        #expect(signature.publicKey.compressedRepresentation == Self.compressedKey)
        #expect(signature.isValid(for: vector.makeIntentMessage(), signer: try Self.signer()))
    }

    @Test("Does not authorize a different message", .tags(.security))
    func rejectsDifferentMessage() throws {
        let signature = try PasskeySignature(serializedRepresentation: Self.referenceSerialization)

        #expect(throws: PasskeyError.challengeMismatch) {
            try signature.verify(.transaction(Data("another transaction".utf8)), signer: try Self.signer())
        }
    }

    @Test("Does not authorize a signature from another key", .tags(.security))
    func rejectsUnexpectedSigner() throws {
        let signature = try PasskeySignature(serializedRepresentation: Self.referenceSerialization)
        let otherKey = P256.Signing.PrivateKey().publicKey.compressedRepresentation
        let otherSigner = try PasskeyPublicKey(compressedRepresentation: otherKey).suiAddress

        #expect(throws: PasskeyError.signerMismatch) {
            try signature.verify(Self.reference.makeIntentMessage(), signer: otherSigner)
        }
        #expect(!signature.isValid(for: Self.reference.makeIntentMessage(), signer: otherSigner))
    }

    @Test("Rejects a tampered ECDSA signature", .tags(.security))
    func rejectsTamperedSignature() throws {
        let tamperedAuthenticatorData = Self.reference.authenticatorData.replacingByte(at: 36, with: 0x02)
        let tampered = Self.serialize(authenticatorData: tamperedAuthenticatorData)
        let signature = try PasskeySignature(serializedRepresentation: tampered)

        #expect(throws: PasskeyError.invalidSignature) {
            try signature.verify(Self.reference.makeIntentMessage(), signer: try Self.signer())
        }
    }

    @Test("Rejects malformed serializations", arguments: PasskeySignatureTests.malformedSerializations)
    func rejectsMalformedSerialization(serialization: Serialization) {
        #expect(throws: serialization.expectedError) {
            try PasskeySignature(serializedRepresentation: serialization.bytes)
        }
    }
}

extension PasskeySignatureTests {
    struct Serialization: Sendable, CustomStringConvertible {
        let name: String
        let bytes: Data
        let expectedError: PasskeyError

        var description: String {
            name
        }
    }

    private static let normalizedSignature = reference.normalizedSignature

    static let malformedSerializations: [Serialization] = [
        Serialization(name: "empty", bytes: Data(), expectedError: .malformedPasskeySignature),
        Serialization(name: "flag only", bytes: Data([0x06]), expectedError: .malformedPasskeySignature),
        Serialization(
            name: "secp256r1 flag",
            bytes: referenceSerialization.replacingByte(at: 0, with: 0x02),
            expectedError: .malformedPasskeySignature
        ),
        Serialization(name: "truncated", bytes: referenceSerialization.dropLast(), expectedError: .malformedPasskeySignature),
        Serialization(
            name: "trailing byte",
            bytes: referenceSerialization + Data([0x00]),
            expectedError: .malformedPasskeySignature
        ),
        Serialization(
            name: "ed25519 user signature",
            bytes: serialize(userSignature: Data([0x00]) + normalizedSignature + compressedKey),
            expectedError: .malformedPasskeySignature
        ),
        Serialization(
            name: "short user signature",
            bytes: serialize(userSignature: Data([0x02]) + normalizedSignature + compressedKey.dropLast()),
            expectedError: .malformedPasskeySignature
        ),
        Serialization(
            name: "high-S user signature",
            bytes: serialize(userSignature: Data([0x02]) + highSSignature() + compressedKey),
            expectedError: .invalidSignatureEncoding
        ),
        Serialization(
            name: "invalid public key",
            bytes: serialize(userSignature: Data([0x02]) + normalizedSignature + compressedKey.replacingByte(at: 0, with: 0x05)),
            expectedError: .invalidPublicKey
        ),
    ]

    private static func signer() throws -> SuiAddress {
        try PasskeyPublicKey(compressedRepresentation: compressedKey).suiAddress
    }

    private static func highSSignature() -> Data {
        let highS = vectors.signing.first { $0.name == "transactionHighS" }
        let raw = highS.flatMap { try? P256.Signing.ECDSASignature(derRepresentation: $0.derSignature).rawRepresentation }
        return raw ?? Data()
    }

    private static func serialize(
        authenticatorData: Data = reference.authenticatorData,
        userSignature: Data = Data([0x02]) + reference.normalizedSignature + vectors.publicKey.compressed
    ) -> Data {
        var encoder = BCSEncoder()
        encoder.encode(byte: 0x06)
        encoder.encode(byteVector: authenticatorData)
        encoder.encode(string: reference.clientDataJSON)
        encoder.encode(byteVector: userSignature)
        return encoder.data
    }
}
