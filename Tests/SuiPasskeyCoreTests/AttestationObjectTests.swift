import Foundation
@testable import SuiPasskeyCore
import SuiPasskeyTestSupport
import Testing

@Suite("WebAuthn attestation object")
struct AttestationObjectTests {
    private let vectors = ConformanceVectors.shared

    @Test("Extracts the attested credential", .tags(.conformance))
    func extractsAttestedCredential() throws {
        let attestation = try AttestationObject(rawValue: vectors.registration.attestationObject)
        let credential = try #require(attestation.authenticatorData.attestedCredentialData)

        #expect(attestation.format == "none")
        #expect(attestation.authenticatorData.flags.contains([.userPresent, .userVerified, .attestedCredentialData]))
        #expect(credential.credentialID == vectors.credentialID)
        #expect(credential.publicKey.x963Representation == vectors.publicKey.uncompressed)
    }

    @Test("Rejects truncated attestation objects", arguments: [1, 10, 50, 100])
    func rejectsTruncatedAttestationObject(prefixLength: Int) {
        let truncated = vectors.registration.attestationObject.prefix(prefixLength)

        #expect(throws: PasskeyError.malformedAttestationObject) {
            try AttestationObject(rawValue: truncated)
        }
    }

    @Test("Rejects objects without a format or authenticator data", arguments: AttestationObjectTests.incompleteObjects)
    func rejectsIncompleteObject(object: Data) {
        #expect(throws: PasskeyError.malformedAttestationObject) {
            try AttestationObject(rawValue: object)
        }
    }

    @Test("Rejects trailing bytes after the attestation object")
    func rejectsTrailingBytes() {
        #expect(throws: PasskeyError.malformedAttestationObject) {
            try AttestationObject(rawValue: vectors.registration.attestationObject + Data([0x00]))
        }
    }
}

extension AttestationObjectTests {
    static let incompleteObjects: [Data] = [
        Data([0xA0]),
        Data([0xA1, 0x63]) + Data("fmt".utf8) + Data([0x64]) + Data("none".utf8),
        Data([0x80]),
        Data([0xA2, 0x63]) + Data("fmt".utf8) + Data([0x01, 0x68]) + Data("authData".utf8) + Data([0x40]),
    ]
}
