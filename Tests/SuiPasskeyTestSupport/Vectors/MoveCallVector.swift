import Foundation

public struct MoveCallVector: Decodable, Sendable, CustomStringConvertible {
    public let name: String
    public let package: String
    public let module: String
    public let function: String
    public let sharedObject: SharedObjectVector?
    public let arguments: [UInt16]
    public let transactionKind: Data

    public var description: String {
        name
    }
}
