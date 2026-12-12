import AuthenticationServices

/// Errors raised by the platform authenticator.
public enum PasskeyAuthorizationError: Error, Equatable, Sendable {
    case cancelled
    case requestInProgress
    case unexpectedCredential
    case failed(code: Int)

    init(_ error: any Error) {
        if let authorizationError = error as? ASAuthorizationError, authorizationError.code == .canceled {
            self = .cancelled
        } else {
            self = .failed(code: (error as NSError).code)
        }
    }
}
