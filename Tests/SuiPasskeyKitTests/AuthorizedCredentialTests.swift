import Foundation
@testable import SuiPasskeyKit
import Testing

@Suite("Authorized credential")
struct AuthorizedCredentialTests {
    @Test("Copies every registration field")
    func mapsRegistration() throws {
        let credential = try AuthorizedCredential(credential: PlatformRegistrationCredentialStub())

        let expected = PasskeyRegistration(credentialID: Data([0x01]), attestationObject: Data([0x02]), clientDataJSON: Data([0x03]))
        #expect(credential == .registration(expected))
    }

    @Test("Copies every assertion field")
    func mapsAssertion() throws {
        let credential = try AuthorizedCredential(credential: PlatformAssertionCredentialStub())

        let expected = PasskeyAssertion(
            credentialID: Data([0x01]),
            authenticatorData: Data([0x02]),
            clientDataJSON: Data([0x03]),
            signature: Data([0x04])
        )
        #expect(credential == .assertion(expected))
    }

    @Test("Rejects a registration without an attestation object")
    func rejectsMissingAttestationObject() {
        #expect(throws: PasskeyAuthorizationError.missingAttestationObject) {
            try AuthorizedCredential(credential: PlatformRegistrationCredentialStub(rawAttestationObject: nil))
        }
    }

    @Test(
        "Rejects an assertion without authenticator data or signature",
        arguments: [
            PlatformAssertionCredentialStub(authenticatorDataIfPresent: nil),
            PlatformAssertionCredentialStub(signatureIfPresent: nil),
        ]
    )
    func rejectsIncompleteAssertion(credential: PlatformAssertionCredentialStub) {
        #expect(throws: PasskeyAuthorizationError.unexpectedCredential) {
            try AuthorizedCredential(credential: credential)
        }
    }

    @Test("Rejects credentials that are not passkeys")
    func rejectsOtherCredentials() {
        #expect(throws: PasskeyAuthorizationError.unexpectedCredential) {
            try AuthorizedCredential(credential: "password")
        }
    }
}
