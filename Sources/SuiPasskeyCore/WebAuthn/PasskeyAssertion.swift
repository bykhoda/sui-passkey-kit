import Foundation

/// The raw result of a passkey assertion ceremony.
public struct PasskeyAssertion: Equatable, Sendable {
    /// The ID of the credential that signed.
    public let credentialID: Data
    /// The WebAuthn authenticator data, signed together with the client data hash.
    public let authenticatorData: Data
    /// The WebAuthn client data JSON as produced by the platform.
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
