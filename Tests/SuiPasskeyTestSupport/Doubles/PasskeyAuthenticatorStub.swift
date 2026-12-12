import Foundation
import SuiPasskeyKit

/// Returns canned ceremony results without recording how it was called.
public struct PasskeyAuthenticatorStub: PasskeyAuthenticating {
    public let relyingPartyID: String

    private let registration: Result<PasskeyRegistration, any Error>
    private let assertion: Result<PasskeyAssertion, any Error>

    public init(
        relyingPartyID: String = ConformanceVectors.shared.relyingPartyID,
        registration: Result<PasskeyRegistration, any Error> = .success(ConformanceVectors.shared.registration.makeRegistration()),
        assertion: Result<PasskeyAssertion, any Error> = .success(ConformanceVectors.shared.signing[0].makeAssertion())
    ) {
        self.relyingPartyID = relyingPartyID
        self.registration = registration
        self.assertion = assertion
    }

    public func register(challenge: Data, userID: Data, userName: String) async throws -> PasskeyRegistration {
        try registration.get()
    }

    public func authenticate(challenge: Data, allowedCredentialIDs: [Data]) async throws -> PasskeyAssertion {
        try assertion.get()
    }
}
