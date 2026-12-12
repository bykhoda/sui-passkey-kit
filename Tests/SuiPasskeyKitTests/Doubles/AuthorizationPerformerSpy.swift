import AuthenticationServices
@testable import SuiPasskeyKit
import Testing

@MainActor
final class AuthorizationPerformerSpy: AuthorizationPerforming {
    private static let maximumYieldCount = 1_000

    private(set) var requests: [ASAuthorizationRequest] = []
    private(set) weak var session: AuthorizationSession?

    func perform(_ requests: [ASAuthorizationRequest], session: AuthorizationSession) {
        self.requests = requests
        self.session = session
    }

    func waitForSession() async throws -> AuthorizationSession {
        var remainingYields = Self.maximumYieldCount
        while session == nil, remainingYields > 0 {
            await Task.yield()
            remainingYields -= 1
        }
        return try #require(session)
    }

    func makeController() -> ASAuthorizationController {
        ASAuthorizationController(authorizationRequests: requests)
    }
}
