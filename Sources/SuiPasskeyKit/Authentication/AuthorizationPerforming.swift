import AuthenticationServices

@MainActor
protocol AuthorizationPerforming {
    func perform(_ requests: [ASAuthorizationRequest], session: AuthorizationSession)
}
