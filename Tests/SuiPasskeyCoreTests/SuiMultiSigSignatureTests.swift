import CryptoKit
import Foundation
import SuiPasskeyCore
import SuiPasskeyTestSupport
import Testing

@Suite("Multisig signature")
struct SuiMultiSigSignatureTests {
    private static let vectors = ConformanceVectors.shared.multiSigs
    private static let passkeyAndDevice = vectors[0]
    private static let passkeyAndBackup = vectors[1]
    private static let deviceAndBackup = vectors[2]

    @Test("Round-trips the TS SDK serialization", .tags(.conformance), arguments: ConformanceVectors.shared.multiSigs)
    func roundTripsReferenceSerialization(vector: MultiSigVector) throws {
        let serialized = try vector.serializedSignatureData

        let signature = try SuiMultiSigSignature(serializedRepresentation: serialized)

        #expect(signature.serializedRepresentation == serialized)
        #expect(signature.base64EncodedString() == vector.serializedSignature)
        #expect(try signature.publicKey == vector.makePublicKey())
        #expect(try signature.signatures == vector.makeMemberSignatures())
        #expect(serialized.suffix(vector.publicKey.count) == vector.publicKey)
    }

    @Test(
        "Combines member signatures in any order like the TS SDK",
        .tags(.conformance),
        arguments: ConformanceVectors.shared.multiSigs
    )
    func combinesLikeTypeScript(vector: MultiSigVector) throws {
        let publicKey = try vector.makePublicKey()
        let memberSignatures = try vector.makeMemberSignatures()

        let inOrder = try SuiMultiSigSignature(combining: memberSignatures, publicKey: publicKey)
        let reversed = try SuiMultiSigSignature(combining: memberSignatures.reversed(), publicKey: publicKey)

        #expect(try inOrder.serializedRepresentation == vector.serializedSignatureData)
        #expect(reversed == inOrder)
        #expect(reversed.signatures == memberSignatures)
    }

    @Test("Refuses a signature from a key outside the committee", .tags(.security))
    func refusesSignatureFromOutsider() throws {
        let backupSignature = try Self.passkeyAndBackup.makeMemberSignatures()[1]
        let deviceSignature = try Self.passkeyAndDevice.makeMemberSignatures()[1]

        #expect(throws: PasskeyError.signerMismatch) {
            try SuiMultiSigSignature(combining: [deviceSignature, backupSignature], publicKey: Self.passkeyAndDevice.makePublicKey())
        }
    }

    @Test("Refuses two signatures from one member", .tags(.security))
    func refusesRepeatedMember() throws {
        let deviceSignature = try Self.passkeyAndDevice.makeMemberSignatures()[1]

        #expect(throws: PasskeyError.malformedMultiSigSignature) {
            try SuiMultiSigSignature(combining: [deviceSignature, deviceSignature], publicKey: Self.passkeyAndDevice.makePublicKey())
        }
    }

    @Test("Refuses signatures that fall short of the threshold", .tags(.security))
    func refusesInsufficientWeight() throws {
        let deviceSignature = try Self.passkeyAndDevice.makeMemberSignatures()[1]

        #expect(throws: PasskeyError.insufficientSignatureWeight) {
            try SuiMultiSigSignature(combining: [deviceSignature], publicKey: Self.passkeyAndDevice.makePublicKey())
        }
        #expect(throws: PasskeyError.insufficientSignatureWeight) {
            try SuiMultiSigSignature(combining: [], publicKey: Self.passkeyAndDevice.makePublicKey())
        }
    }

    @Test("Refuses a light member that signs alone below the threshold", .tags(.security))
    func refusesLightMemberBelowThreshold() throws {
        let committee = try Self.committeeWithHeavyLastMember(weight: 1)
        let deviceSigning = try Self.deviceTransactionSigning()
        let memberSignature = try Self.signature(of: deviceSigning)

        #expect(throws: PasskeyError.insufficientSignatureWeight) {
            try SuiMultiSigSignature(combining: [.mldsa65(memberSignature)], publicKey: committee)
        }
    }

    @Test("Refuses a passkey signature that carries a key other than its member's", .tags(.security))
    func refusesPasskeySignatureFromAnotherKey() throws {
        let reference = try Self.passkeyAndDevice.makeSignature()
        let otherPasskey = try PasskeyPublicKey(compressedRepresentation: P256.Signing.PrivateKey().publicKey.compressedRepresentation)
        let committee = Self.committee(passkey: otherPasskey.compressedRepresentation)
        let forged = MultiSigSignatureBuilder(signature: reference, bitmap: 0b11, committee: committee).build()

        #expect(Self.committee(passkey: ConformanceVectors.shared.publicKey.compressed) == Self.passkeyAndDevice.publicKey)
        #expect(throws: PasskeyError.signerMismatch) {
            try SuiMultiSigSignature(serializedRepresentation: forged)
        }
    }

    @Test("Rejects malformed serializations", arguments: try SuiMultiSigSignatureTests.malformedSerializations())
    func rejectsMalformedSerialization(serialization: Serialization) {
        #expect(throws: serialization.expectedError) {
            try SuiMultiSigSignature(serializedRepresentation: serialization.bytes)
        }
    }

    #if compiler(>=6.2)
    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Verifies TS SDK signatures", .tags(.conformance), arguments: ConformanceVectors.shared.multiSigs)
    func verifiesTypeScriptSignature(vector: MultiSigVector) throws {
        let signature = try vector.makeSignature()
        let signer = try #require(SuiAddress(vector.suiAddress))

        try signature.verify(vector.makeIntentMessage(), signer: signer)

        #expect(signature.isValid(for: vector.makeIntentMessage(), signer: signer))
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Does not authorize another committee", .tags(.security))
    func rejectsUnexpectedSigner() throws {
        let signature = try Self.passkeyAndBackup.makeSignature()
        let otherSigner = try #require(SuiAddress(Self.passkeyAndDevice.suiAddress))

        #expect(throws: PasskeyError.signerMismatch) {
            try signature.verify(Self.passkeyAndBackup.makeIntentMessage(), signer: otherSigner)
        }
        #expect(!signature.isValid(for: Self.passkeyAndBackup.makeIntentMessage(), signer: otherSigner))
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Does not authorize a different message", .tags(.security))
    func rejectsDifferentMessage() throws {
        let message = IntentMessage.transaction(Data("another transaction".utf8))

        #expect(throws: PasskeyError.challengeMismatch) {
            try Self.passkeyAndDevice.makeSignature().verify(message, signer: Self.signer(of: Self.passkeyAndDevice))
        }
        #expect(throws: PasskeyError.invalidSignature) {
            try Self.deviceAndBackup.makeSignature().verify(message, signer: Self.signer(of: Self.deviceAndBackup))
        }
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Rejects a tampered ML-DSA-65 member signature", .tags(.security))
    func rejectsTamperedMemberSignature() throws {
        var memberSignatures = try Self.passkeyAndDevice.makeMemberSignatures()
        guard case .mldsa65(let deviceSignature) = memberSignatures[1] else {
            Issue.record("Expected an ML-DSA-65 member signature")
            return
        }
        let flipped = deviceSignature.rawRepresentation.replacingByte(at: 100, with: ~deviceSignature.rawRepresentation[100])
        memberSignatures[1] = try .mldsa65(MLDSA65Signature(rawRepresentation: flipped, publicKey: deviceSignature.publicKey))
        let tampered = try SuiMultiSigSignature(combining: memberSignatures, publicKey: Self.passkeyAndDevice.makePublicKey())

        #expect(throws: PasskeyError.invalidSignature) {
            try tampered.verify(Self.passkeyAndDevice.makeIntentMessage(), signer: Self.signer(of: Self.passkeyAndDevice))
        }
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Rejects a serialization signed below the threshold", .tags(.security))
    func rejectsSerializationBelowThreshold() throws {
        let reference = try Self.passkeyAndDevice.makeSignature()
        var builder = MultiSigSignatureBuilder(signature: reference, bitmap: 0b10, committee: Self.passkeyAndDevice.publicKey)
        builder.signatures.removeFirst()
        let signature = try SuiMultiSigSignature(serializedRepresentation: builder.build())

        #expect(throws: PasskeyError.insufficientSignatureWeight) {
            try signature.verify(Self.passkeyAndDevice.makeIntentMessage(), signer: Self.signer(of: Self.passkeyAndDevice))
        }
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Authorizes the last member alone when its weight reaches the threshold", .tags(.security))
    func authorizesHeavyLastMember() throws {
        let committee = try Self.committeeWithHeavyLastMember(weight: 2)
        let deviceSigning = try Self.deviceTransactionSigning()
        let memberSignature = try Self.signature(of: deviceSigning)

        let signature = try SuiMultiSigSignature(combining: [.mldsa65(memberSignature)], publicKey: committee)
        let serialized = signature.serializedRepresentation
        let bitmapOffset = 3 + MLDSA65Signature.rawLength

        #expect(serialized.dropFirst(bitmapOffset).prefix(2) == Data([0x00, 0x02]))
        #expect(try SuiMultiSigSignature(serializedRepresentation: serialized) == signature)
        try signature.verify(.transaction(deviceSigning.payload), signer: committee.suiAddress)
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Rejects a serialization without signatures", .tags(.security))
    func rejectsSerializationWithoutSignatures() throws {
        let empty = MultiSigSignatureBuilder(signatures: [], bitmap: 0, committee: Self.passkeyAndDevice.publicKey).build()
        let signature = try SuiMultiSigSignature(serializedRepresentation: empty)
        let signer = try Self.signer(of: Self.passkeyAndDevice)

        #expect(throws: PasskeyError.insufficientSignatureWeight) {
            try signature.verify(Self.passkeyAndDevice.makeIntentMessage(), signer: signer)
        }
        #expect(!signature.isValid(for: Self.passkeyAndDevice.makeIntentMessage(), signer: signer))
    }
    #endif
}

extension SuiMultiSigSignatureTests {
    struct Serialization: Sendable, CustomStringConvertible {
        let name: String
        let bytes: Data
        let expectedError: PasskeyError

        var description: String {
            name
        }
    }

    static func malformedSerializations() throws -> [Serialization] {
        let reference = try passkeyAndDevice.serializedSignatureData
        let signature = try passkeyAndDevice.makeSignature()
        let committee = passkeyAndDevice.publicKey
        let valid = MultiSigSignatureBuilder(signature: signature, bitmap: 0b11, committee: committee)
        var wrongFlag = valid
        wrongFlag.flag = 0x06
        var swapped = valid
        swapped.signatures.reverse()
        var tooMany = valid
        tooMany.signatures = Array(repeating: valid.signatures[1], count: SuiMultiSigPublicKey.maximumMemberCount + 1)
        var unsupported = valid
        unsupported.signatures[0] = .variant(0, payload: Data(count: 64))
        var malformedPasskey = valid
        malformedPasskey.signatures[0] = .passkey(Data([0x02]))
        return [
            Serialization(name: "empty", bytes: Data(), expectedError: .malformedMultiSigSignature),
            Serialization(name: "flag only", bytes: Data([0x03]), expectedError: .malformedMultiSigSignature),
            Serialization(name: "passkey flag", bytes: wrongFlag.build(), expectedError: .malformedMultiSigSignature),
            Serialization(name: "truncated", bytes: reference.dropLast(), expectedError: .malformedMultiSigSignature),
            Serialization(name: "trailing byte", bytes: reference + Data([0x00]), expectedError: .malformedMultiSigSignature),
            Serialization(name: "bitmap of one member", bytes: builder(valid, bitmap: 0b01), expectedError: .malformedMultiSigSignature),
            Serialization(name: "bitmap past committee", bytes: builder(valid, bitmap: 0b101), expectedError: .malformedMultiSigSignature),
            Serialization(name: "bitmap past ten bits", bytes: builder(valid, bitmap: 0x0403), expectedError: .malformedMultiSigSignature),
            Serialization(name: "signatures out of committee order", bytes: swapped.build(), expectedError: .malformedMultiSigSignature),
            Serialization(name: "eleven signatures", bytes: tooMany.build(), expectedError: .malformedMultiSigSignature),
            Serialization(name: "Ed25519 signature", bytes: unsupported.build(), expectedError: .unsupportedPublicKeyAlgorithm),
            Serialization(name: "malformed passkey signature", bytes: malformedPasskey.build(), expectedError: .malformedPasskeySignature),
            Serialization(
                name: "Ed25519 member",
                bytes: builder(valid, committee: committee.replacingByte(at: 1, with: 0x00)),
                expectedError: .unsupportedPublicKeyAlgorithm
            ),
            Serialization(
                name: "unreachable threshold",
                bytes: builder(valid, committee: committee.dropLast(2) + Data([0x03, 0x00])),
                expectedError: .invalidMultiSigPublicKey
            ),
        ] + malformedCommittees(of: valid)
    }

    private static func malformedCommittees(of valid: MultiSigSignatureBuilder) -> [Serialization] {
        let passkey = ConformanceVectors.shared.publicKey.compressed
        let device = ConformanceVectors.shared.mldsa65.keys[0].publicKey
        let invalid = PasskeyError.invalidMultiSigPublicKey
        let elevenMembers = (0...SuiMultiSigPublicKey.maximumMemberCount).map { index in
            MultiSigSignatureBuilder.Member(variant: 5, publicKey: Data(repeating: UInt8(index), count: device.count), weight: 1)
        }
        let repeatedMember = MultiSigSignatureBuilder.Member(variant: 5, publicKey: device, weight: 1)
        let committees: KeyValuePairs<String, Data> = [
            "committee without members": MultiSigSignatureBuilder.committee(members: [], threshold: 1),
            "committee of eleven": MultiSigSignatureBuilder.committee(members: elevenMembers, threshold: 1),
            "member without weight": committee(passkey: passkey, passkeyWeight: 0, threshold: 1),
            "zero threshold": committee(passkey: passkey, threshold: 0),
            "invalid passkey key": committee(passkey: Data([0x05]) + passkey.dropFirst()),
            "truncated committee": committee(passkey: passkey).dropLast(),
            "repeated member": MultiSigSignatureBuilder.committee(members: [repeatedMember, repeatedMember], threshold: 2),
        ]
        let errors: [String: PasskeyError] = [
            "committee of eleven": .malformedMultiSigSignature,
            "invalid passkey key": .invalidPublicKey,
            "truncated committee": .malformedMultiSigSignature,
        ]
        return committees.map { name, committee in
            Serialization(name: name, bytes: builder(valid, committee: committee), expectedError: errors[name] ?? invalid)
        }
    }

    private static func committee(passkey: Data, passkeyWeight: UInt8 = 1, threshold: UInt16 = 2) -> Data {
        MultiSigSignatureBuilder.committee(
            members: [
                MultiSigSignatureBuilder.Member(variant: 4, publicKey: passkey, weight: passkeyWeight),
                MultiSigSignatureBuilder.Member(variant: 5, publicKey: ConformanceVectors.shared.mldsa65.keys[0].publicKey, weight: 1),
            ],
            threshold: threshold
        )
    }

    private static func committeeWithHeavyLastMember(weight: UInt8) throws -> SuiMultiSigPublicKey {
        let device = try MLDSA65PublicKey(rawRepresentation: ConformanceVectors.shared.mldsa65.keys[0].publicKey)
        let others = try (0..<(SuiMultiSigPublicKey.maximumMemberCount - 1)).map { index in
            let key = try MLDSA65PublicKey(rawRepresentation: Data(repeating: UInt8(index), count: MLDSA65PublicKey.rawLength))
            return SuiMultiSigPublicKey.Member(publicKey: .mldsa65(key), weight: 1)
        }
        let last = SuiMultiSigPublicKey.Member(publicKey: .mldsa65(device), weight: weight)
        return try SuiMultiSigPublicKey(members: others + [last], threshold: 2)
    }

    private static func signature(of vector: MLDSA65SigningVector) throws -> MLDSA65Signature {
        try MLDSA65Signature(serializedRepresentation: try #require(Data(base64Encoded: vector.serializedSignature)))
    }

    private static func deviceTransactionSigning() throws -> MLDSA65SigningVector {
        try #require(ConformanceVectors.shared.mldsa65.signing.first { $0.key == "device" && $0.intentScope == "TransactionData" })
    }

    private static func builder(_ base: MultiSigSignatureBuilder, bitmap: UInt16? = nil, committee: Data? = nil) -> Data {
        var builder = base
        builder.bitmap = bitmap ?? base.bitmap
        builder.committee = committee ?? base.committee
        return builder.build()
    }

    private static func signer(of vector: MultiSigVector) throws -> SuiAddress {
        try #require(SuiAddress(vector.suiAddress))
    }
}
