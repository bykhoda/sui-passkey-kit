import Foundation

public struct AddressAliasObjectVector: Decodable, Sendable, CustomStringConvertible {
    public let name: String
    public let owner: String
    public let objectId: String

    public var description: String {
        name
    }
}
