import Foundation

/// The raw result of a passkey registration ceremony.
public struct PasskeyRegistration: Equatable, Sendable {
    public let credentialID: Data
    public let attestationObject: Data
    public let clientDataJSON: Data

    public init(credentialID: Data, attestationObject: Data, clientDataJSON: Data) {
        self.credentialID = credentialID
        self.attestationObject = attestationObject
        self.clientDataJSON = clientDataJSON
    }
}
