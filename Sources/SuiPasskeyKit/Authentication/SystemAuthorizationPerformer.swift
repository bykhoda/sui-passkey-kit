import AuthenticationServices

@MainActor
struct SystemAuthorizationPerformer: AuthorizationPerforming {
    func perform(_ requests: [ASAuthorizationRequest], session: AuthorizationSession) {
        let controller = ASAuthorizationController(authorizationRequests: requests)
        controller.delegate = session
        controller.presentationContextProvider = session
        controller.performRequests()
    }
}
