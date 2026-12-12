import AuthenticationServices

/// Errors raised by ``PlatformPasskeyAuthenticator``.
///
/// Cancelling the calling task throws `CancellationError` instead.
public enum PasskeyAuthorizationError: Error, Equatable, Sendable {
    /// The user dismissed the system sheet, or no passkey matched the request.
    case cancelled
    /// Another ceremony of the same authenticator is still running.
    case requestInProgress
    /// The system returned a credential of another kind than the ceremony requested.
    case unexpectedCredential
    /// The registration did not include an attestation object.
    case missingAttestationObject
    /// The system reported another error, identified by its domain and code,
    /// for example `ASAuthorizationError.failed` when the associated domain is not configured.
    case failed(domain: String, code: Int)

    init(_ error: any Error) {
        let nsError = error as NSError
        if nsError.domain == ASAuthorizationErrorDomain, nsError.code == ASAuthorizationError.canceled.rawValue {
            self = .cancelled
        } else {
            self = .failed(domain: nsError.domain, code: nsError.code)
        }
    }
}
