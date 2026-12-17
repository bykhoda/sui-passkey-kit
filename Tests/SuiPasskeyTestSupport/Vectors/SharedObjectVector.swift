import Foundation

public struct SharedObjectVector: Decodable, Sendable {
    public let objectId: String
    public let initialSharedVersion: String
    public let mutable: Bool?
}
