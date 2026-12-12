import AuthenticationServices

/// Performs passkey ceremonies with the platform authenticator through AuthenticationServices.
///
/// The relying party must be listed in the app's `webcredentials` associated domains. One ceremony runs at a time;
/// cancelling the calling task dismisses the system sheet and throws `CancellationError`.
@MainActor
public final class PlatformPasskeyAuthenticator: PasskeyAuthenticating {
    nonisolated public let relyingPartyID: String

    private let presentationAnchor: @MainActor () -> ASPresentationAnchor
    private let performer: any AuthorizationPerforming
    private var activeSession: AuthorizationSession?

    /// - Parameters:
    ///   - relyingPartyID: The domain that owns the passkeys.
    ///   - presentationAnchor: Returns the window that presents the system passkey sheet.
    public convenience init(
        relyingPartyID: String,
        presentationAnchor: @escaping @MainActor () -> ASPresentationAnchor
    ) {
        self.init(
            relyingPartyID: relyingPartyID,
            presentationAnchor: presentationAnchor,
            performer: SystemAuthorizationPerformer()
        )
    }

    init(
        relyingPartyID: String,
        presentationAnchor: @escaping @MainActor () -> ASPresentationAnchor,
        performer: any AuthorizationPerforming
    ) {
        self.relyingPartyID = relyingPartyID
        self.presentationAnchor = presentationAnchor
        self.performer = performer
    }

    public func register(challenge: Data, userID: Data, userName: String) async throws -> PasskeyRegistration {
        let request = credentialProvider.createCredentialRegistrationRequest(
            challenge: challenge,
            name: userName,
            userID: userID
        )
        request.userVerificationPreference = .required
        request.attestationPreference = .none
        guard case .registration(let registration) = try await perform(request) else {
            throw PasskeyAuthorizationError.unexpectedCredential
        }
        return registration
    }

    public func authenticate(challenge: Data, allowedCredentialIDs: [Data]) async throws -> PasskeyAssertion {
        let request = credentialProvider.createCredentialAssertionRequest(challenge: challenge)
        request.userVerificationPreference = .required
        request.allowedCredentials = allowedCredentialIDs.map {
            ASAuthorizationPlatformPublicKeyCredentialDescriptor(credentialID: $0)
        }
        guard case .assertion(let assertion) = try await perform(request) else {
            throw PasskeyAuthorizationError.unexpectedCredential
        }
        return assertion
    }

    private var credentialProvider: ASAuthorizationPlatformPublicKeyCredentialProvider {
        ASAuthorizationPlatformPublicKeyCredentialProvider(relyingPartyIdentifier: relyingPartyID)
    }

    private func perform(_ request: ASAuthorizationRequest) async throws -> AuthorizedCredential {
        try Task.checkCancellation()
        guard activeSession == nil else {
            throw PasskeyAuthorizationError.requestInProgress
        }
        let session = AuthorizationSession(presentationAnchor: presentationAnchor)
        activeSession = session
        defer { activeSession = nil }
        return try await withTaskCancellationHandler {
            try await session.run { performer.perform([request], session: $0) }
        } onCancel: {
            Task { @MainActor in
                session.cancel()
            }
        }
    }
}
