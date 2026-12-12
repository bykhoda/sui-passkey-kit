import Foundation

/// The ceremony result extracted from an AuthenticationServices credential.
enum AuthorizedCredential: Equatable, Sendable {
    case registration(PasskeyRegistration)
    case assertion(PasskeyAssertion)

    init(credential: Any) throws(PasskeyAuthorizationError) {
        switch credential {
        case let registration as any PlatformRegistrationCredential:
            guard let attestationObject = registration.rawAttestationObject else {
                throw .missingAttestationObject
            }
            self = .registration(
                PasskeyRegistration(
                    credentialID: registration.credentialID,
                    attestationObject: attestationObject,
                    clientDataJSON: registration.rawClientDataJSON
                )
            )
        case let assertion as any PlatformAssertionCredential:
            guard
                let authenticatorData = assertion.authenticatorDataIfPresent,
                let signature = assertion.signatureIfPresent
            else {
                throw .unexpectedCredential
            }
            self = .assertion(
                PasskeyAssertion(
                    credentialID: assertion.credentialID,
                    authenticatorData: authenticatorData,
                    clientDataJSON: assertion.rawClientDataJSON,
                    signature: signature
                )
            )
        default:
            throw .unexpectedCredential
        }
    }
}
