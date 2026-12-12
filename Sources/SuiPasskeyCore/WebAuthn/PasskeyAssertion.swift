import Foundation

/// The raw result of a passkey assertion ceremony.
public struct PasskeyAssertion: Equatable, Sendable {
    public let credentialID: Data
    public let authenticatorData: Data
    public let clientDataJSON: Data
    /// The DER-encoded ECDSA signature produced by the authenticator.
    public let signature: Data

    public init(credentialID: Data, authenticatorData: Data, clientDataJSON: Data, signature: Data) {
        self.credentialID = credentialID
        self.authenticatorData = authenticatorData
        self.clientDataJSON = clientDataJSON
        self.signature = signature
    }
}
