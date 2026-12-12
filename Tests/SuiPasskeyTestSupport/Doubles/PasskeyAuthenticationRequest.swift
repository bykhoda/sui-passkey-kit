import Foundation

public struct PasskeyAuthenticationRequest: Equatable, Sendable {
    public let challenge: Data
    public let allowedCredentialIDs: [Data]

    public init(challenge: Data, allowedCredentialIDs: [Data]) {
        self.challenge = challenge
        self.allowedCredentialIDs = allowedCredentialIDs
    }
}
