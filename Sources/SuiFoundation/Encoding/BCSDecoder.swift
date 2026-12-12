import Foundation

/// Reads values encoded with Binary Canonical Serialization.
public struct BCSDecoder: Sendable {
    private let data: Data
    private var offset: Int

    public init(data: Data) {
        self.data = data
        offset = data.startIndex
    }

    public var isAtEnd: Bool {
        offset == data.endIndex
    }

    public mutating func decodeByte() throws(BCSError) -> UInt8 {
        guard offset < data.endIndex else {
            throw .unexpectedEndOfData
        }
        defer { offset += 1 }
        return data[offset]
    }

    public mutating func decodeRawBytes(count: Int) throws(BCSError) -> Data {
        guard (0...(data.endIndex - offset)).contains(count) else {
            throw .unexpectedEndOfData
        }
        defer { offset += count }
        return Data(data[offset..<offset + count])
    }

    /// Decodes a canonical unsigned LEB128 integer that fits into `UInt32`.
    public mutating func decodeULEB128() throws(BCSError) -> Int {
        var value: UInt64 = 0
        var shift: UInt64 = 0
        while true {
            let byte = try decodeByte()
            value |= UInt64(byte & 0x7F) << shift
            if byte & 0x80 == 0 {
                guard shift == 0 || byte != 0 else {
                    throw .nonCanonicalULEB128
                }
                break
            }
            shift += 7
            guard shift < 35 else {
                throw .malformedULEB128
            }
        }
        guard value <= UInt64(UInt32.max) else {
            throw .malformedULEB128
        }
        return Int(value)
    }

    public mutating func decodeByteVector() throws(BCSError) -> Data {
        let count = try decodeULEB128()
        return try decodeRawBytes(count: count)
    }

    public mutating func decodeString() throws(BCSError) -> String {
        let bytes = try decodeByteVector()
        guard let string = String(data: bytes, encoding: .utf8) else {
            throw .invalidUTF8
        }
        return string
    }
}
