import Foundation

public struct PublicKeyVector: Decodable, Sendable {
    public let compressed: Data
    public let uncompressed: Data
    public let suiAddress: String
}
