internal import SuiFoundation
import Foundation

/// A specific version of an owned object, as a transaction references it.
public struct SuiObjectReference: Hashable, Sendable {
    /// The length of an object digest in bytes.
    public static let digestLength = 32

    public let objectID: SuiAddress
    public let version: UInt64
    public let digest: Data

    /// Returns `nil` when `digest` is not 32 bytes long.
    public init?(objectID: SuiAddress, version: UInt64, digest: Data) {
        guard digest.count == Self.digestLength else {
            return nil
        }
        self.objectID = objectID
        self.version = version
        self.digest = Data(digest)
    }

    init?(decoder: inout BCSDecoder) {
        guard
            let objectIDBytes = try? decoder.decodeRawBytes(count: SuiAddress.length),
            let objectID = SuiAddress(rawValue: objectIDBytes),
            let version = try? decoder.decodeUInt64(),
            let digest = try? decoder.decodeByteVector()
        else {
            return nil
        }
        self.init(objectID: objectID, version: version, digest: digest)
    }

    func encode(into encoder: inout BCSEncoder) {
        encoder.encode(rawBytes: objectID.rawValue)
        encoder.encode(uint64: version)
        encoder.encode(byteVector: digest)
    }
}
