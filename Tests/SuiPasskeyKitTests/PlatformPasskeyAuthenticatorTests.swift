import AuthenticationServices
@testable import SuiPasskeyKit
import SuiPasskeyTestSupport
import Testing

@MainActor
@Suite("Platform authenticator")
struct PlatformPasskeyAuthenticatorTests {
    private static let relyingPartyID = "example.com"
    private static let canceled = ASAuthorizationError(.canceled)

    private let performer = AuthorizationPerformerSpy()

    @Test("Exposes the relying party it was created for")
    func exposesRelyingParty() {
        let authenticator = PlatformPasskeyAuthenticator(relyingPartyID: Self.relyingPartyID) { ASPresentationAnchor() }

        #expect(authenticator.relyingPartyID == Self.relyingPartyID)
    }

    @Test("Builds a user-verified assertion request for the allowed credentials")
    func buildsAssertionRequest() async throws {
        let authenticator = makeAuthenticator()
        let challenge = Data([0x01, 0x02, 0x03])
        let credentialID = Data([0xAA, 0xBB])

        let ceremony = Task { try await authenticator.authenticate(challenge: challenge, allowedCredentialIDs: [credentialID]) }
        let session = try await performer.waitForSession()
        let request = try #require(performer.requests.first as? ASAuthorizationPlatformPublicKeyCredentialAssertionRequest)

        #expect(request.challenge == challenge)
        #expect(request.relyingPartyIdentifier == Self.relyingPartyID)
        #expect(request.userVerificationPreference == .required)
        #expect(request.allowedCredentials.map(\.credentialID) == [credentialID])

        session.authorizationController(controller: performer.makeController(), didCompleteWithError: Self.canceled)
        _ = await ceremony.result
    }

    @Test("Builds a user-verified registration request without attestation")
    func buildsRegistrationRequest() async throws {
        let authenticator = makeAuthenticator()

        let ceremony = Task { try await authenticator.register(challenge: Data([0x01]), userID: Data([0x02]), userName: "alice") }
        let session = try await performer.waitForSession()
        let request = try #require(performer.requests.first as? ASAuthorizationPlatformPublicKeyCredentialRegistrationRequest)

        #expect(request.challenge == Data([0x01]))
        #expect(request.name == "alice")
        #expect(request.userID == Data([0x02]))
        #expect(request.userVerificationPreference == .required)
        #expect(request.attestationPreference == .none)

        session.authorizationController(controller: performer.makeController(), didCompleteWithError: Self.canceled)
        _ = await ceremony.result
    }

    @Test("Returns the registration delivered by the system")
    func returnsRegistration() async throws {
        let authenticator = makeAuthenticator()

        let ceremony = Task { try await authenticator.register(challenge: Data([0x01]), userID: Data([0x02]), userName: "alice") }
        let session = try await performer.waitForSession()
        session.complete(with: Result { try AuthorizedCredential(credential: PlatformRegistrationCredentialStub()) })

        let registration = try await ceremony.value
        #expect(registration.attestationObject == Data([0x02]))
    }

    @Test("Returns the assertion delivered by the system")
    func returnsAssertion() async throws {
        let authenticator = makeAuthenticator()

        let ceremony = Task { try await authenticator.authenticate(challenge: Data([0x01]), allowedCredentialIDs: []) }
        let session = try await performer.waitForSession()
        session.complete(with: Result { try AuthorizedCredential(credential: PlatformAssertionCredentialStub()) })

        let assertion = try await ceremony.value
        #expect(assertion.signature == Data([0x04]))
    }

    @Test("Rejects an assertion delivered for a registration")
    func rejectsAssertionForRegistration() async throws {
        let authenticator = makeAuthenticator()

        let ceremony = Task { try await authenticator.register(challenge: Data([0x01]), userID: Data([0x02]), userName: "alice") }
        let session = try await performer.waitForSession()
        session.complete(with: Result { try AuthorizedCredential(credential: PlatformAssertionCredentialStub()) })

        await #expect(throws: PasskeyAuthorizationError.unexpectedCredential) {
            try await ceremony.value
        }
    }

    @Test("Rejects a registration delivered for an assertion")
    func rejectsRegistrationForAssertion() async throws {
        let authenticator = makeAuthenticator()

        let ceremony = Task { try await authenticator.authenticate(challenge: Data([0x01]), allowedCredentialIDs: []) }
        let session = try await performer.waitForSession()
        session.complete(with: Result { try AuthorizedCredential(credential: PlatformRegistrationCredentialStub()) })

        await #expect(throws: PasskeyAuthorizationError.unexpectedCredential) {
            try await ceremony.value
        }
    }

    @Test("Maps system errors", arguments: PlatformPasskeyAuthenticatorTests.systemErrors)
    func mapsSystemErrors(mapping: ErrorMapping) async throws {
        let authenticator = makeAuthenticator()

        let ceremony = Task { try await authenticator.authenticate(challenge: Data([0x01]), allowedCredentialIDs: []) }
        let session = try await performer.waitForSession()
        session.authorizationController(controller: performer.makeController(), didCompleteWithError: mapping.error)

        await #expect(throws: mapping.expected) {
            try await ceremony.value
        }
    }

    @Test("Presents the sheet from the provided anchor")
    func providesPresentationAnchor() async throws {
        let anchor = ASPresentationAnchor()
        let authenticator = makeAuthenticator(anchor: anchor)

        let ceremony = Task { try await authenticator.authenticate(challenge: Data([0x01]), allowedCredentialIDs: []) }
        let session = try await performer.waitForSession()

        #expect(session.presentationAnchor(for: performer.makeController()) === anchor)

        session.authorizationController(controller: performer.makeController(), didCompleteWithError: Self.canceled)
        _ = await ceremony.result
    }

    @Test("Rejects overlapping ceremonies until the running one completes")
    func rejectsOverlappingCeremonies() async throws {
        let authenticator = makeAuthenticator()

        let ceremony = Task { try await authenticator.authenticate(challenge: Data([0x01]), allowedCredentialIDs: []) }
        let session = try await performer.waitForSession()

        for _ in 0..<2 {
            await #expect(throws: PasskeyAuthorizationError.requestInProgress) {
                try await authenticator.authenticate(challenge: Data([0x02]), allowedCredentialIDs: [])
            }
        }
        #expect(performer.performCount == 1)

        session.authorizationController(controller: performer.makeController(), didCompleteWithError: Self.canceled)
        _ = await ceremony.result
    }

    @Test("Accepts a new ceremony once the previous one completes")
    func acceptsNextCeremony() async throws {
        let authenticator = makeAuthenticator()

        let first = Task { try await authenticator.authenticate(challenge: Data([0x01]), allowedCredentialIDs: []) }
        try await performer.waitForSession()
            .authorizationController(controller: performer.makeController(), didCompleteWithError: Self.canceled)
        _ = await first.result

        let second = Task { try await authenticator.authenticate(challenge: Data([0x02]), allowedCredentialIDs: []) }
        let session = try await performer.waitForPerformCount(2)
        session.complete(with: Result { try AuthorizedCredential(credential: PlatformAssertionCredentialStub()) })

        #expect(try await second.value.credentialID == Data([0x01]))
    }

    @Test("Resumes the caller once, with the first outcome")
    func resumesOnce() async throws {
        let authenticator = makeAuthenticator()

        let ceremony = Task { try await authenticator.authenticate(challenge: Data([0x01]), allowedCredentialIDs: []) }
        let session = try await performer.waitForSession()
        session.authorizationController(controller: performer.makeController(), didCompleteWithError: Self.canceled)
        session.authorizationController(controller: performer.makeController(), didCompleteWithError: ASAuthorizationError(.failed))

        await #expect(throws: PasskeyAuthorizationError.cancelled) {
            try await ceremony.value
        }
    }

    @Test("Dismisses the sheet and throws CancellationError when the task is cancelled")
    func cancelsRunningCeremony() async throws {
        let authenticator = makeAuthenticator()

        let ceremony = Task { try await authenticator.authenticate(challenge: Data([0x01]), allowedCredentialIDs: []) }
        _ = try await performer.waitForSession()
        ceremony.cancel()

        await #expect(throws: CancellationError.self) {
            try await ceremony.value
        }
        #expect(performer.flow.cancelCount == 1)
    }

    @Test("Accepts a new ceremony once a cancelled one has finished")
    func acceptsCeremonyAfterCancellation() async throws {
        let authenticator = makeAuthenticator()

        let cancelled = Task { try await authenticator.authenticate(challenge: Data([0x01]), allowedCredentialIDs: []) }
        _ = try await performer.waitForSession()
        cancelled.cancel()
        _ = await cancelled.result

        let next = Task { try await authenticator.authenticate(challenge: Data([0x02]), allowedCredentialIDs: []) }
        let session = try await performer.waitForPerformCount(2)
        session.complete(with: Result { try AuthorizedCredential(credential: PlatformAssertionCredentialStub()) })

        #expect(try await next.value.credentialID == Data([0x01]))
    }

    @Test("Never presents the sheet for an already cancelled task")
    func skipsCancelledTask() async {
        let authenticator = makeAuthenticator()

        let ceremony = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await authenticator.authenticate(challenge: Data([0x01]), allowedCredentialIDs: [])
        }

        await #expect(throws: CancellationError.self) {
            try await ceremony.value
        }
        #expect(performer.performCount == 0)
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
            session.authorizationController(controller: performer.makeController(), didCompleteWithError: Self.canceled)
            _ = await ceremony.result
        }

        #expect(tracker.leakedTypeNames.isEmpty)
    }

    private func makeAuthenticator(
        performer: AuthorizationPerformerSpy? = nil,
        anchor: ASPresentationAnchor = ASPresentationAnchor()
    ) -> PlatformPasskeyAuthenticator {
        PlatformPasskeyAuthenticator(
            relyingPartyID: Self.relyingPartyID,
            presentationAnchor: { anchor },
            performer: performer ?? self.performer
        )
    }
}

extension PlatformPasskeyAuthenticatorTests {
    struct ErrorMapping: Sendable, CustomStringConvertible {
        let description: String
        let error: any Error & Sendable
        let expected: PasskeyAuthorizationError
    }

    nonisolated static let systemErrors: [ErrorMapping] = [
        ErrorMapping(description: "canceled", error: ASAuthorizationError(.canceled), expected: .cancelled),
        ErrorMapping(
            description: "failed",
            error: ASAuthorizationError(.failed),
            expected: .failed(domain: ASAuthorizationErrorDomain, code: ASAuthorizationError.Code.failed.rawValue)
        ),
        ErrorMapping(
            description: "same code in another domain",
            error: CocoaError(CocoaError.Code(rawValue: ASAuthorizationError.Code.canceled.rawValue)),
            expected: .failed(domain: NSCocoaErrorDomain, code: ASAuthorizationError.Code.canceled.rawValue)
        ),
    ]
}
