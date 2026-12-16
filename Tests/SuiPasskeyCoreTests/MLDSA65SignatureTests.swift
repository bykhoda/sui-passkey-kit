import CryptoKit
import Foundation
import SuiPasskeyCore
import SuiPasskeyTestSupport
import Testing

@Suite("ML-DSA-65 signature")
struct MLDSA65SignatureTests {
    private static let vectors = ConformanceVectors.shared.mldsa65
    private static let reference = vectors.signing[0]

    @Test("Round-trips the TS SDK serialization", .tags(.conformance), arguments: ConformanceVectors.shared.mldsa65.signing)
    func roundTripsReferenceSerialization(vector: MLDSA65SigningVector) throws {
        let serialized = try #require(Data(base64Encoded: vector.serializedSignature))

        let signature = try MLDSA65Signature(serializedRepresentation: serialized)

        #expect(signature.serializedRepresentation == serialized)
        #expect(signature.base64EncodedString() == vector.serializedSignature)
        #expect(signature.rawRepresentation == vector.signature)
        #expect(try signature.publicKey.rawRepresentation == Self.key(named: vector.key).publicKey)
    }

    @Test("Rejects a raw signature of another length", arguments: [0, MLDSA65Signature.rawLength - 1, MLDSA65Signature.rawLength + 1])
    func rejectsRawSignatureOfAnotherLength(length: Int) throws {
        let key = try MLDSA65PublicKey(rawRepresentation: Self.vectors.keys[0].publicKey)

        #expect(throws: PasskeyError.malformedMLDSA65Signature) {
            try MLDSA65Signature(rawRepresentation: Data(count: length), publicKey: key)
        }
    }

    @Test("Rejects malformed serializations", arguments: try MLDSA65SignatureTests.malformedSerializations())
    func rejectsMalformedSerialization(serialization: Serialization) {
        #expect(throws: PasskeyError.malformedMLDSA65Signature) {
            try MLDSA65Signature(serializedRepresentation: serialization.bytes)
        }
    }

    #if compiler(>=6.2)
    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Verifies TS SDK signatures", .tags(.conformance), arguments: ConformanceVectors.shared.mldsa65.signing)
    func verifiesTypeScriptSignature(vector: MLDSA65SigningVector) throws {
        let signature = try MLDSA65Signature(serializedRepresentation: try #require(Data(base64Encoded: vector.serializedSignature)))
        let signer = try #require(SuiAddress(Self.key(named: vector.key).suiAddress))
        let message: IntentMessage = vector.intentScope == "PersonalMessage"
            ? .personalMessage(vector.payload)
            : .transaction(vector.payload)

        try signature.verify(message, signer: signer)

        #expect(message.digest == vector.digest)
        #expect(signature.isValid(for: message, signer: signer))
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Does not authorize a different message", .tags(.security))
    func rejectsDifferentMessage() throws {
        let signature = try Self.referenceSignature()

        #expect(throws: PasskeyError.invalidSignature) {
            try signature.verify(.transaction(Data("another transaction".utf8)), signer: signature.publicKey.suiAddress)
        }
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Keeps a transaction signature from passing as a personal message", .tags(.security))
    func separatesIntents() throws {
        let signature = try Self.referenceSignature()

        #expect(throws: PasskeyError.invalidSignature) {
            try signature.verify(.personalMessage(Self.reference.payload), signer: signature.publicKey.suiAddress)
        }
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Does not authorize another signer", .tags(.security))
    func rejectsUnexpectedSigner() throws {
        let signature = try Self.referenceSignature()
        let otherSigner = try MLDSA65PublicKey(rawRepresentation: Self.vectors.keys[1].publicKey).suiAddress

        #expect(throws: PasskeyError.signerMismatch) {
            try signature.verify(.transaction(Self.reference.payload), signer: otherSigner)
        }
        #expect(!signature.isValid(for: .transaction(Self.reference.payload), signer: otherSigner))
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Rejects a tampered signature", .tags(.security), arguments: [0, MLDSA65Signature.rawLength / 2, MLDSA65Signature.rawLength - 1])
    func rejectsTamperedSignature(offset: Int) throws {
        let signature = try Self.referenceSignature()
        let flipped = signature.rawRepresentation.replacingByte(at: offset, with: ~signature.rawRepresentation[offset])
        let tampered = try MLDSA65Signature(rawRepresentation: flipped, publicKey: signature.publicKey)

        #expect(throws: PasskeyError.invalidSignature) {
            try tampered.verify(.transaction(Self.reference.payload), signer: signature.publicKey.suiAddress)
        }
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Accepts what CryptoKit signs with a key derived from the TS SDK seed", .tags(.conformance))
    func acceptsCryptoKitSignature() throws {
        let vector = Self.vectors.keys[0]
        let privateKey = try MLDSA65.PrivateKey(seedRepresentation: vector.seed, publicKey: nil)
        let message = IntentMessage.transaction(Self.reference.payload)

        let signature = try MLDSA65Signature(
            rawRepresentation: privateKey.signature(for: message.digest),
            publicKey: MLDSA65PublicKey(rawRepresentation: privateKey.publicKey.rawRepresentation)
        )

        #expect(privateKey.publicKey.rawRepresentation == vector.publicKey)
        try signature.verify(message, signer: try #require(SuiAddress(vector.suiAddress)))
    }
    #endif
}

extension MLDSA65SignatureTests {
    struct Serialization: Sendable, CustomStringConvertible {
        let name: String
        let bytes: Data

        var description: String {
            name
        }
    }

    static func malformedSerializations() throws -> [Serialization] {
        let reference = try #require(Data(base64Encoded: Self.reference.serializedSignature))
        return [
            Serialization(name: "empty", bytes: Data()),
            Serialization(name: "flag only", bytes: Data([0x07])),
            Serialization(name: "passkey flag", bytes: reference.replacingByte(at: 0, with: 0x06)),
            Serialization(name: "truncated", bytes: reference.dropLast()),
            Serialization(name: "trailing byte", bytes: reference + Data([0x00])),
            Serialization(name: "public key missing", bytes: reference.prefix(1 + MLDSA65Signature.rawLength)),
        ]
    }

    private static func key(named name: String) throws -> MLDSA65KeyVector {
        try #require(vectors.keys.first { $0.name == name })
    }

    private static func referenceSignature() throws -> MLDSA65Signature {
        try MLDSA65Signature(serializedRepresentation: try #require(Data(base64Encoded: reference.serializedSignature)))
    }
}
