import Foundation

public struct MLDSA65Vectors: Decodable, Sendable {
    public let keys: [MLDSA65KeyVector]
    public let signing: [MLDSA65SigningVector]
}
