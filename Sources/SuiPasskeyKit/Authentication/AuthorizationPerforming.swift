import AuthenticationServices

/// Starts an authorization flow whose results are delivered to `session`.
@MainActor
protocol AuthorizationPerforming {
    func perform(_ requests: [ASAuthorizationRequest], session: AuthorizationSession) -> any AuthorizationCancelling
}
