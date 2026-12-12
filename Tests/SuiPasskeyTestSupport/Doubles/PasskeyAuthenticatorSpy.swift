import Foundation
import SuiPasskeyKit

/// Records every ceremony request and answers with the wrapped stub.
public actor PasskeyAuthenticatorSpy: PasskeyAuthenticating {
    nonisolated public let relyingPartyID: String

    public private(set) var registrationRequests: [PasskeyRegistrationRequest] = []
    public private(set) var authenticationRequests: [PasskeyAuthenticationRequest] = []

    private let stub: PasskeyAuthenticatorStub

    public init(stub: PasskeyAuthenticatorStub = PasskeyAuthenticatorStub()) {
        self.stub = stub
        relyingPartyID = stub.relyingPartyID
    }

    public func register(challenge: Data, userID: Data, userName: String) async throws -> PasskeyRegistration {
        registrationRequests.append(PasskeyRegistrationRequest(challenge: challenge, userID: userID, userName: userName))
        return try await stub.register(challenge: challenge, userID: userID, userName: userName)
    }

    public func authenticate(challenge: Data, allowedCredentialIDs: [Data]) async throws -> PasskeyAssertion {
        authenticationRequests.append(
            PasskeyAuthenticationRequest(challenge: challenge, allowedCredentialIDs: allowedCredentialIDs)
        )
        return try await stub.authenticate(challenge: challenge, allowedCredentialIDs: allowedCredentialIDs)
    }
}
