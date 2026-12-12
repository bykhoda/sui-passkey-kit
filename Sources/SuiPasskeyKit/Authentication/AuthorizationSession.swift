import AuthenticationServices

@MainActor
final class AuthorizationSession: NSObject {
    private let makePresentationAnchor: @MainActor () -> ASPresentationAnchor
    private var continuation: CheckedContinuation<AuthorizedCredential, any Error>?

    init(
        presentationAnchor: @escaping @MainActor () -> ASPresentationAnchor,
        continuation: CheckedContinuation<AuthorizedCredential, any Error>
    ) {
        makePresentationAnchor = presentationAnchor
        self.continuation = continuation
    }

    private func resume(with result: Result<AuthorizedCredential, any Error>) {
        continuation?.resume(with: result)
        continuation = nil
    }
}

extension AuthorizationSession: @preconcurrency ASAuthorizationControllerDelegate {
    func authorizationController(
        controller: ASAuthorizationController,
        didCompleteWithAuthorization authorization: ASAuthorization
    ) {
        resume(with: Result { try AuthorizedCredential(credential: authorization.credential) })
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: any Error) {
        resume(with: .failure(PasskeyAuthorizationError(error)))
    }
}

extension AuthorizationSession: @preconcurrency ASAuthorizationControllerPresentationContextProviding {
    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        makePresentationAnchor()
    }
}
