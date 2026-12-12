import AuthenticationServices

/// The fields of a platform passkey registration that SuiPasskeyKit reads.
protocol PlatformRegistrationCredential {
    var credentialID: Data { get }
    var rawAttestationObject: Data? { get }
    var rawClientDataJSON: Data { get }
}

/// The fields of a platform passkey assertion that SuiPasskeyKit reads.
///
/// AuthenticationServices imports the authenticator data and the signature as implicitly unwrapped optionals,
/// so they are read through explicitly optional requirements.
protocol PlatformAssertionCredential {
    var credentialID: Data { get }
    var authenticatorDataIfPresent: Data? { get }
    var rawClientDataJSON: Data { get }
    var signatureIfPresent: Data? { get }
}

extension ASAuthorizationPlatformPublicKeyCredentialRegistration: PlatformRegistrationCredential {}

extension ASAuthorizationPlatformPublicKeyCredentialAssertion: PlatformAssertionCredential {
    var authenticatorDataIfPresent: Data? {
        rawAuthenticatorData
    }

    var signatureIfPresent: Data? {
        signature
    }
}
