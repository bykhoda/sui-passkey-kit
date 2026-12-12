import CryptoKit
import Foundation
import SuiPasskeyCore
import SuiPasskeyTestSupport
import Testing

@Suite("Registration verifier", .tags(.security))
struct PasskeyRegistrationVerifierTests {
    private let vectors = ConformanceVectors.shared
    private let verifier = PasskeyRegistrationVerifier(relyingPartyID: ConformanceVectors.shared.relyingPartyID)

    @Test("Extracts the reference public key", .tags(.conformance))
    func extractsReferencePublicKey() throws {
        let registration = vectors.registration
        let publicKey = try verifier.verify(registration.makeRegistration(), challenge: registration.challenge)

        #expect(publicKey.compressedRepresentation == vectors.publicKey.compressed)
    }

    @Test("Rejects a challenge it did not issue")
    func rejectsChallengeMismatch() {
        #expect(throws: PasskeyError.challengeMismatch) {
            try verifier.verify(vectors.registration.makeRegistration(), challenge: Data(repeating: 0xFF, count: 32))
        }
    }

    @Test("Rejects client data that is not the expected JSON", arguments: ["not json", #"{"type":"webauthn.create"}"#])
    func rejectsMalformedClientData(clientDataJSON: String) {
        let registration = vectors.registration

        #expect(throws: PasskeyError.malformedClientData) {
            try verifier.verify(registration.makeRegistration(clientDataJSON: clientDataJSON), challenge: registration.challenge)
        }
    }

    @Test("Rejects client data from an assertion ceremony")
    func rejectsAssertionClientData() {
        let registration = vectors.registration
        let clientDataJSON = registration.clientDataJSON.replacing("webauthn.create", with: "webauthn.get")

        #expect(throws: PasskeyError.unexpectedCeremony("webauthn.get")) {
            try verifier.verify(registration.makeRegistration(clientDataJSON: clientDataJSON), challenge: registration.challenge)
        }
    }

    @Test("Rejects a registration for another relying party")
    func rejectsForeignRelyingParty() {
        let registration = vectors.registration
        let foreignVerifier = PasskeyRegistrationVerifier(relyingPartyID: "attacker.example")

        #expect(throws: PasskeyError.relyingPartyMismatch) {
            try foreignVerifier.verify(registration.makeRegistration(), challenge: registration.challenge)
        }
    }

    @Test("Rejects a credential identifier that differs from the attested one")
    func rejectsCredentialMismatch() {
        let registration = vectors.registration

        #expect(throws: PasskeyError.credentialMismatch) {
            try verifier.verify(
                registration.makeRegistration(credentialID: Data(repeating: 0xAA, count: 16)),
                challenge: registration.challenge
            )
        }
    }

    @Test("Rejects attestations without credential data")
    func rejectsMissingAttestedCredentialData() {
        let registration = vectors.registration

        #expect(throws: PasskeyError.missingAttestedCredentialData) {
            try verifier.verify(
                registration.makeRegistration(attestationObject: attestationWithoutCredentialData()),
                challenge: registration.challenge
            )
        }
    }

    private func attestationWithoutCredentialData() -> Data {
        let relyingPartyIDHash = Data(SHA256.hash(data: Data(vectors.relyingPartyID.utf8)))
        let authenticatorData = relyingPartyIDHash + Data([0x05, 0x00, 0x00, 0x00, 0x00])
        let segments: [Data] = [
            Data([0xA3, 0x63]), Data("fmt".utf8),
            Data([0x64]), Data("none".utf8),
            Data([0x67]), Data("attStmt".utf8), Data([0xA0]),
            Data([0x68]), Data("authData".utf8),
            Data([0x58, UInt8(authenticatorData.count)]), authenticatorData,
        ]
        return segments.reduce(into: Data()) { $0.append($1) }
    }
}
