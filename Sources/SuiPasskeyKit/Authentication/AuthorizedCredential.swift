import AuthenticationServices

enum AuthorizedCredential: Sendable {
    case registration(PasskeyRegistration)
    case assertion(PasskeyAssertion)

    init(credential: any ASAuthorizationCredential) throws {
        switch credential {
        case let registration as ASAuthorizationPlatformPublicKeyCredentialRegistration:
            guard let attestationObject = registration.rawAttestationObject else {
                throw PasskeyAuthorizationError.unexpectedCredential
            }
            self = .registration(
                PasskeyRegistration(
                    credentialID: registration.credentialID,
                    attestationObject: attestationObject,
                    clientDataJSON: registration.rawClientDataJSON
                )
            )
        case let assertion as ASAuthorizationPlatformPublicKeyCredentialAssertion:
            self = .assertion(
                PasskeyAssertion(
                    credentialID: assertion.credentialID,
                    authenticatorData: assertion.rawAuthenticatorData,
                    clientDataJSON: assertion.rawClientDataJSON,
                    signature: assertion.signature
                )
            )
        default:
            throw PasskeyAuthorizationError.unexpectedCredential
        }
    }
}
