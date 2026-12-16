import Foundation

public struct MLDSA65SigningVector: Decodable, Sendable, CustomStringConvertible {
    public let name: String
    public let key: String
    public let intentScope: String
    public let payload: Data
    public let digest: Data
    public let signature: Data
    public let serializedSignature: String

    public var description: String {
        name
    }
}
