import CryptoKit
import Foundation
import SuiPasskeyCore
import SuiPasskeyTestSupport
import Testing

@Suite("Assertion verifier", .tags(.security))
struct PasskeyAssertionVerifierTests {
    private static let flagsOffset = 32

    private let vectors = ConformanceVectors.shared
    private let verifier = PasskeyAssertionVerifier(relyingPartyID: ConformanceVectors.shared.relyingPartyID)

    @Test("Produces the reference signature", .tags(.conformance), arguments: ConformanceVectors.shared.signing)
    func producesReferenceSignature(vector: SigningVector) throws {
        let signature = try verifier.verify(vector.makeAssertion(), challenge: vector.digest, publicKey: publicKey())

        #expect(signature.base64EncodedString() == vector.serializedSignature)
    }

    @Test("Rejects an assertion for another relying party")
    func rejectsForeignRelyingParty() throws {
        let vector = vectors.signing[0]
        let foreignVerifier = PasskeyAssertionVerifier(relyingPartyID: "attacker.example")

        #expect(throws: PasskeyError.relyingPartyMismatch) {
            try foreignVerifier.verify(vector.makeAssertion(), challenge: vector.digest, publicKey: publicKey())
        }
    }

    @Test(
        "Requires user presence and verification",
        arguments: [
            (UInt8(0x04), PasskeyError.userNotPresent),
            (UInt8(0x01), PasskeyError.userNotVerified),
        ]
    )
    func requiresUserPresenceAndVerification(flags: UInt8, expectedError: PasskeyError) throws {
        let vector = vectors.signing[0]
        let authenticatorData = vector.authenticatorData.replacingByte(at: Self.flagsOffset, with: flags)

        #expect(throws: expectedError) {
            try verifier.verify(
                vector.makeAssertion(authenticatorData: authenticatorData),
                challenge: vector.digest,
                publicKey: publicKey()
            )
        }
    }

    @Test("Rejects a challenge that differs from the intent digest")
    func rejectsChallengeMismatch() throws {
        let vector = vectors.signing[0]

        #expect(throws: PasskeyError.challengeMismatch) {
            try verifier.verify(vector.makeAssertion(), challenge: Data(repeating: 0, count: 32), publicKey: publicKey())
        }
    }

    @Test("Rejects client data from a registration ceremony")
    func rejectsRegistrationClientData() throws {
        let vector = vectors.signing[0]
        let clientDataJSON = vector.clientDataJSON.replacing("webauthn.get", with: "webauthn.create")

        #expect(throws: PasskeyError.unexpectedCeremony("webauthn.create")) {
            try verifier.verify(
                vector.makeAssertion(clientDataJSON: clientDataJSON),
                challenge: vector.digest,
                publicKey: publicKey()
            )
        }
    }

    @Test("Rejects client data that is not UTF-8")
    func rejectsNonUTF8ClientData() throws {
        let vector = vectors.signing[0]
        let assertion = PasskeyAssertion(
            credentialID: vectors.credentialID,
            authenticatorData: vector.authenticatorData,
            clientDataJSON: Data([0xC3, 0x28]),
            signature: vector.derSignature
        )

        #expect(throws: PasskeyError.malformedClientData) {
            try verifier.verify(assertion, challenge: vector.digest, publicKey: publicKey())
        }
    }

    @Test("Rejects a signature over different client data")
    func rejectsSignatureOverDifferentData() throws {
        let transaction = vectors.signing[0]
        let personalMessage = vectors.signing[2]

        #expect(throws: PasskeyError.invalidSignature) {
            try verifier.verify(
                transaction.makeAssertion(signature: personalMessage.derSignature),
                challenge: transaction.digest,
                publicKey: publicKey()
            )
        }
    }

    @Test("Rejects a signature checked against another key")
    func rejectsForeignPublicKey() throws {
        let vector = vectors.signing[0]
        let foreignKey = try PasskeyPublicKey(
            compressedRepresentation: P256.Signing.PrivateKey().publicKey.compressedRepresentation
        )

        #expect(throws: PasskeyError.invalidSignature) {
            try verifier.verify(vector.makeAssertion(), challenge: vector.digest, publicKey: foreignKey)
        }
    }

    private func publicKey() throws -> PasskeyPublicKey {
        try PasskeyPublicKey(compressedRepresentation: vectors.publicKey.compressed)
    }
}
