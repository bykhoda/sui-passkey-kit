import AuthenticationServices

/// Bridges one AuthenticationServices flow to `async`/`await` and resumes its caller exactly once.
@MainActor
final class AuthorizationSession: NSObject {
    private let makePresentationAnchor: @MainActor () -> ASPresentationAnchor
    private var continuation: CheckedContinuation<AuthorizedCredential, any Error>?
    private var flow: (any AuthorizationCancelling)?

    init(presentationAnchor: @escaping @MainActor () -> ASPresentationAnchor) {
        makePresentationAnchor = presentationAnchor
    }

    /// Starts the flow with `start` and waits for its outcome.
    func run(_ start: (AuthorizationSession) -> any AuthorizationCancelling) async throws -> AuthorizedCredential {
        try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            flow = start(self)
        }
    }

    /// Resumes the caller with `CancellationError` and dismisses the system sheet.
    func cancel() {
        complete(with: .failure(CancellationError()))
    }

    func complete(with result: Result<AuthorizedCredential, any Error>) {
        guard let continuation else {
            return
        }
        self.continuation = nil
        if case .failure(is CancellationError) = result {
            flow?.cancel()
        }
        flow = nil
        continuation.resume(with: result)
    }
}

extension AuthorizationSession: ASAuthorizationControllerDelegate {
    nonisolated func authorizationController(
        controller: ASAuthorizationController,
        didCompleteWithAuthorization authorization: ASAuthorization
    ) {
        let result = Result { try AuthorizedCredential(credential: authorization.credential) }
        MainActor.assumeIsolated {
            complete(with: result.mapError { $0 })
        }
    }

    nonisolated func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: any Error) {
        let failure = PasskeyAuthorizationError(error)
        MainActor.assumeIsolated {
            complete(with: .failure(failure))
        }
    }
}

extension AuthorizationSession: ASAuthorizationControllerPresentationContextProviding {
    nonisolated func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            makePresentationAnchor()
        }
    }
}
