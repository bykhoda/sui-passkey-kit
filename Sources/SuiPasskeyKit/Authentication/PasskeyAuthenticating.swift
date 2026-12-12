import Foundation

/// Performs passkey registration and assertion ceremonies for a relying party.
public protocol PasskeyAuthenticating: Sendable {
    var relyingPartyID: String { get }

    func register(challenge: Data, userID: Data, userName: String) async throws -> PasskeyRegistration
    func authenticate(challenge: Data, allowedCredentialIDs: [Data]) async throws -> PasskeyAssertion
}
