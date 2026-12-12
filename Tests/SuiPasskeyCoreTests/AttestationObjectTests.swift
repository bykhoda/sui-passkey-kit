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

    @Test("Rejects keys that are not ES256")
    func rejectsUnsupportedAlgorithm() throws {
        let eddsaKey = vectors.registration.coseKey.replacingByte(at: 4, with: 0x27)
        var decoder = CBORDecoder(data: eddsaKey)
        let value = try decoder.decodeValue()

        #expect(throws: PasskeyError.unsupportedPublicKeyAlgorithm) {
            try COSEKey(cbor: value)
        }
    }

    @Test("Rejects authenticator data shorter than the fixed header")
    func rejectsShortAuthenticatorData() {
        #expect(throws: PasskeyError.malformedAuthenticatorData) {
            try AuthenticatorData(rawValue: Data(repeating: 0, count: 36))
        }
    }
}
