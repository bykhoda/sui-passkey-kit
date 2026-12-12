import Foundation

/// The raw result of a passkey registration ceremony.
public struct PasskeyRegistration: Equatable, Sendable {
    /// The ID of the new credential.
    public let credentialID: Data
    /// The CBOR attestation object, which carries the authenticator data and the public key.
    public let attestationObject: Data
    /// The WebAuthn client data JSON as produced by the platform.
    public let clientDataJSON: Data

    public init(credentialID: Data, attestationObject: Data, clientDataJSON: Data) {
        self.credentialID = credentialID
        self.attestationObject = attestationObject
        self.clientDataJSON = clientDataJSON
    }
}
