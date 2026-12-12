import Foundation

/// Serializes values using Binary Canonical Serialization, the wire format of Sui.
package struct BCSEncoder: Sendable {
    package private(set) var data = Data()

    package init() {}

    package mutating func encode(byte: UInt8) {
        data.append(byte)
    }

    package mutating func encode(rawBytes bytes: some DataProtocol) {
        data.append(contentsOf: bytes)
    }

    /// Encodes `value` as a little-endian `u16`.
    package mutating func encode(uint16 value: UInt16) {
        withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
    }

    /// Encodes `value` as a little-endian `u64`.
    package mutating func encode(uint64 value: UInt64) {
        withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
    }

    /// Encodes `value` as an unsigned LEB128 integer.
    package mutating func encode(uleb128 value: Int) {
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
    package mutating func encode(byteVector bytes: some DataProtocol) {
        precondition(bytes.count <= BCS.maximumSequenceLength, "BCS sequences are limited to 2^31 - 1 elements")
        encode(uleb128: bytes.count)
        encode(rawBytes: bytes)
    }

    /// Encodes a length-prefixed UTF-8 string.
    package mutating func encode(string: String) {
        encode(byteVector: Data(string.utf8))
    }
}
