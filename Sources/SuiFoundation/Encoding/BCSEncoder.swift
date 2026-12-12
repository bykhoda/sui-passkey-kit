import Foundation

/// Serializes values using Binary Canonical Serialization, the wire format of Sui.
public struct BCSEncoder: Sendable {
    public private(set) var data = Data()

    public init() {}

    public mutating func encode(byte: UInt8) {
        data.append(byte)
    }

    public mutating func encode(rawBytes bytes: some DataProtocol) {
        data.append(contentsOf: bytes)
    }

    /// Encodes `value` as an unsigned LEB128 integer.
    public mutating func encode(uleb128 value: Int) {
        precondition(value >= 0, "ULEB128 cannot encode negative values")
        var remaining = UInt64(value)
        repeat {
            var byte = UInt8(remaining & 0x7F)
            remaining >>= 7
            if remaining != 0 {
                byte |= 0x80
            }
            data.append(byte)
        } while remaining != 0
    }

    /// Encodes a length-prefixed `vector<u8>`.
    public mutating func encode(byteVector bytes: some DataProtocol) {
        precondition(bytes.count <= BCS.maximumSequenceLength, "BCS sequences are limited to 2^31 - 1 elements")
        encode(uleb128: bytes.count)
        encode(rawBytes: bytes)
    }

    /// Encodes a length-prefixed UTF-8 string.
    public mutating func encode(string: String) {
        encode(byteVector: Data(string.utf8))
    }
}
