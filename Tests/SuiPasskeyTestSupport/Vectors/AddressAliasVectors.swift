import Foundation

public struct AddressAliasVectors: Decodable, Sendable {
    public let stateObjectId: String
    public let objects: [AddressAliasObjectVector]
    public let calls: [AddressAliasCallVector]
}
