import Foundation

public struct Blake2bVector: Decodable, Sendable, CustomStringConvertible {
    public let input: Data
    public let outputLength: Int
    public let digest: Data

    public var description: String {
        "\(input.count) bytes → \(outputLength * 8) bits"
    }
}
