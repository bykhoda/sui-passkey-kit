import Foundation

public struct AddressAliasCallVector: Decodable, Sendable, CustomStringConvertible {
    public let name: String
    public let function: String
    public let sharedObject: SharedObjectVector
    public let alias: String?
    public let aliases: [String]?
    public let transactionKind: Data

    public var description: String {
        name
    }
}
