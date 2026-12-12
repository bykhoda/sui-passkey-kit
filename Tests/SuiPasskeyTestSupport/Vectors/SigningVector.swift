import Foundation

public struct SigningVector: Decodable, Sendable, CustomStringConvertible {
    public let name: String
    public let intentScope: String
    public let payload: Data
    public let intentMessage: Data
    public let digest: Data
    public let authenticatorData: Data
    public let clientDataJSON: String
    public let derSignature: Data
    public let normalizedSignature: Data
    public let serializedSignature: String
    public let recoveryCandidates: [Data]

    public var description: String {
        name
    }
}
