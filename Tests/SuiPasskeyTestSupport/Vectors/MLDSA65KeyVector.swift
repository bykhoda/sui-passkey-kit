import Foundation

public struct MLDSA65KeyVector: Decodable, Sendable, CustomStringConvertible {
    public let name: String
    public let seed: Data
    public let publicKey: Data
    public let suiAddress: String

    public var description: String {
        name
    }
}
