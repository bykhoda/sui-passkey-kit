import Foundation

public struct ULEB128Vector: Decodable, Sendable, CustomStringConvertible {
    public let value: Int
    public let encoded: Data

    public var description: String {
        String(value)
    }
}
