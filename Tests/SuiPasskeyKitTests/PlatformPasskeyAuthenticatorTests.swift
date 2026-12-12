import AuthenticationServices
@testable import SuiPasskeyKit
import SuiPasskeyTestSupport
import Testing

@MainActor
@Suite("Platform authenticator")
struct PlatformPasskeyAuthenticatorTests {
    private static let relyingPartyID = "example.com"

    @Test("Builds a user-verified assertion request for the allowed credentials")
    func buildsAssertionRequest() async throws {
        let performer = AuthorizationPerformerSpy()
        let authenticator = makeAuthenticator(performer: performer)
        let challenge = Data([0x01, 0x02, 0x03])
        let credentialID = Data([0xAA, 0xBB])

        let ceremony = Task { try await authenticator.authenticate(challenge: challenge, allowedCredentialIDs: [credentialID]) }
        let session = try await performer.waitForSession()
        let request = try #require(performer.requests.first as? ASAuthorizationPlatformPublicKeyCredentialAssertionRequest)

        #expect(request.challenge == challenge)
        #expect(request.relyingPartyIdentifier == Self.relyingPartyID)
        #expect(request.userVerificationPreference == .required)
        #expect(request.allowedCredentials.map(\.credentialID) == [credentialID])

        session.authorizationController(controller: performer.makeController(), didCompleteWithError: ASAuthorizationError(.canceled))
        _ = await ceremony.result
    }

    @Test("Builds a user-verified registration request")
    func buildsRegistrationRequest() async throws {
        let performer = AuthorizationPerformerSpy()
        let authenticator = makeAuthenticator(performer: performer)

        let ceremony = Task { try await authenticator.register(challenge: Data([0x01]), userID: Data([0x02]), userName: "danila") }
        let session = try await performer.waitForSession()
        let request = try #require(performer.requests.first as? ASAuthorizationPlatformPublicKeyCredentialRegistrationRequest)

        #expect(request.name == "danila")
        #expect(request.userID == Data([0x02]))
        #expect(request.userVerificationPreference == .required)

        session.authorizationController(controller: performer.makeController(), didCompleteWithError: ASAuthorizationError(.canceled))
        _ = await ceremony.result
    }

    @Test(
        "Maps system errors",
        arguments: [
            (ASAuthorizationError.Code.canceled, PasskeyAuthorizationError.cancelled),
            (.failed, .failed(code: ASAuthorizationError.Code.failed.rawValue)),
        ]
    )
    func mapsSystemErrors(code: ASAuthorizationError.Code, expectedError: PasskeyAuthorizationError) async throws {
        let performer = AuthorizationPerformerSpy()
        let authenticator = makeAuthenticator(performer: performer)

        let ceremony = Task { try await authenticator.authenticate(challenge: Data([0x01]), allowedCredentialIDs: []) }
        let session = try await performer.waitForSession()
        session.authorizationController(controller: performer.makeController(), didCompleteWithError: ASAuthorizationError(code))

        await #expect(throws: expectedError) {
            try await ceremony.value
        }
    }

    @Test("Rejects overlapping ceremonies")
    func rejectsOverlappingCeremonies() async throws {
        let performer = AuthorizationPerformerSpy()
        let authenticator = makeAuthenticator(performer: performer)

        let ceremony = Task { try await authenticator.authenticate(challenge: Data([0x01]), allowedCredentialIDs: []) }
        let session = try await performer.waitForSession()

        await #expect(throws: PasskeyAuthorizationError.requestInProgress) {
            try await authenticator.authenticate(challenge: Data([0x02]), allowedCredentialIDs: [])
        }

        session.authorizationController(controller: performer.makeController(), didCompleteWithError: ASAuthorizationError(.canceled))
        _ = await ceremony.result
    }

    @Test("Releases the authenticator and its session after a ceremony", .tags(.memory))
    func releasesObjectsAfterCeremony() async throws {
        let tracker = LeakTracker()

        do {
            let performer = AuthorizationPerformerSpy()
            let authenticator = makeAuthenticator(performer: performer)
            tracker.track(authenticator)
            tracker.track(performer)

            let ceremony = Task { try await authenticator.authenticate(challenge: Data([0x01]), allowedCredentialIDs: []) }
            let session = try await performer.waitForSession()
            tracker.track(session)
            session.authorizationController(controller: performer.makeController(), didCompleteWithError: ASAuthorizationError(.canceled))
            _ = await ceremony.result
        }

        #expect(tracker.leakedTypeNames.isEmpty)
    }

    private func makeAuthenticator(performer: AuthorizationPerformerSpy) -> PlatformPasskeyAuthenticator {
        PlatformPasskeyAuthenticator(
            relyingPartyID: Self.relyingPartyID,
            presentationAnchor: { ASPresentationAnchor() },
            performer: performer
        )
    }
}
