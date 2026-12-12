import AuthenticationServices

/// A running authorization flow that can be dismissed.
@MainActor
protocol AuthorizationCancelling: AnyObject {
    func cancel()
}

extension ASAuthorizationController: AuthorizationCancelling {}
