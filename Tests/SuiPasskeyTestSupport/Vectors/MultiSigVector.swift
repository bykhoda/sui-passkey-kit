import Foundation

public struct MultiSigVector: Decodable, Sendable, CustomStringConvertible {
    public struct Member: Decodable, Sendable {
        public let scheme: String
        public let publicKey: Data
        public let weight: UInt8
    }

    public let name: String
    public let members: [Member]
    public let threshold: UInt16
    public let publicKey: Data
    public let suiAddress: String
    public let intentScope: String
    public let payload: Data
    public let memberSignatures: [String]
    public let serializedSignature: String

    public var description: String {
        name
    }
}
