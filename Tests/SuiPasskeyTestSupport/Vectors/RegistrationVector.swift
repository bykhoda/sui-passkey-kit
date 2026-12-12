import Foundation

public struct RegistrationVector: Decodable, Sendable {
    public let authenticatorData: Data
    public let attestationObject: Data
    public let coseKey: Data
    public let challenge: Data
    public let clientDataJSON: String
}
