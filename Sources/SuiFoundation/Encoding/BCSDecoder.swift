import Foundation

/// Reads values encoded with Binary Canonical Serialization.
package struct BCSDecoder: Sendable {
    private let data: Data
    private var offset: Int

    package init(data: Data) {
        self.data = data
        offset = data.startIndex
    }

    package var isAtEnd: Bool {
        offset == data.endIndex
    }

    package mutating func decodeByte() throws(BCSError) -> UInt8 {
        guard offset < data.endIndex else {
            throw .unexpectedEndOfData
        }
        defer { offset += 1 }
        return data[offset]
    }

    package mutating func decodeRawBytes(count: Int) throws(BCSError) -> Data {
        guard (0...(data.endIndex - offset)).contains(count) else {
            throw .unexpectedEndOfData
        }
        defer { offset += count }
        return Data(data[offset..<offset + count])
    }

    /// Decodes a little-endian `u16`.
    package mutating func decodeUInt16() throws(BCSError) -> UInt16 {
        try decodeRawBytes(count: MemoryLayout<UInt16>.size).reversed().reduce(0) { $0 << 8 | UInt16($1) }
    }

    /// Decodes a little-endian `u64`.
    package mutating func decodeUInt64() throws(BCSError) -> UInt64 {
        try decodeRawBytes(count: MemoryLayout<UInt64>.size).reversed().reduce(0) { $0 << 8 | UInt64($1) }
    }

    /// Decodes a canonical unsigned LEB128 integer that fits into `UInt32`.
    package mutating func decodeULEB128() throws(BCSError) -> Int {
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

    /// Decodes a length-prefixed `vector<u8>`.
    package mutating func decodeByteVector() throws(BCSError) -> Data {
        let count = try decodeULEB128()
        guard count <= BCS.maximumSequenceLength else {
            throw .sequenceTooLong
        }
        return try decodeRawBytes(count: count)
    }

    /// Decodes a length-prefixed UTF-8 string, keeping every byte, including a leading byte order mark.
    package mutating func decodeString() throws(BCSError) -> String {
        try Self.decodeUTF8(decodeByteVector())
    }

    private static func decodeUTF8(_ bytes: Data) throws(BCSError) -> String {
        var scalars = String.UnicodeScalarView()
        var codeUnits = bytes.makeIterator()
        var codec = UTF8()
        while true {
            switch codec.decode(&codeUnits) {
            case .scalarValue(let scalar):
                scalars.append(scalar)
            case .emptyInput:
                return String(scalars)
            case .error:
                throw .invalidUTF8
            }
        }
    }
}
