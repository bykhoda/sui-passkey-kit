import AuthenticationServices
@testable import SuiPasskeyKit
import Testing

@MainActor
final class AuthorizationPerformerSpy: AuthorizationPerforming {
    private static let maximumYieldCount = 1_000

    private(set) var requests: [ASAuthorizationRequest] = []
    private(set) var performCount = 0
    private(set) weak var session: AuthorizationSession?
    private(set) var flow = AuthorizationFlowSpy()

    func perform(_ requests: [ASAuthorizationRequest], session: AuthorizationSession) -> any AuthorizationCancelling {
        self.requests = requests
        self.session = session
        performCount += 1
        flow = AuthorizationFlowSpy()
        return flow
    }

    func waitForSession() async throws -> AuthorizationSession {
        try await waitForPerformCount(1)
    }

    func waitForPerformCount(_ count: Int) async throws -> AuthorizationSession {
        var remainingYields = Self.maximumYieldCount
        while performCount < count, remainingYields > 0 {
            await Task.yield()
            remainingYields -= 1
        }
        return try #require(session)
    }

    func makeController() -> ASAuthorizationController {
        ASAuthorizationController(authorizationRequests: requests)
    }
}

@MainActor
final class AuthorizationFlowSpy: AuthorizationCancelling {
    private(set) var cancelCount = 0

    func cancel() {
        cancelCount += 1
    }
}
