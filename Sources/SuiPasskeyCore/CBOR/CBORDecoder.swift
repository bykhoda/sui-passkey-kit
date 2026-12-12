import Foundation

struct CBORDecoder {
    private static let maximumNestingDepth = 16

    private let data: Data
    private var offset: Int

    init(data: Data) {
        self.data = data
        offset = data.startIndex
    }

    var isAtEnd: Bool {
        offset == data.endIndex
    }

    var consumedByteCount: Int {
        offset - data.startIndex
    }

    mutating func decodeValue() throws(CBORError) -> CBORValue {
        try decodeValue(depth: 0)
    }

    private var remainingByteCount: Int {
        data.endIndex - offset
    }

    private mutating func decodeValue(depth: Int) throws(CBORError) -> CBORValue {
        guard depth < Self.maximumNestingDepth else {
            throw .nestingTooDeep
        }
        let initialByte = try readByte()
        let majorType = initialByte >> 5
        let additionalInformation = initialByte & 0x1F

        switch majorType {
        case 0:
            return .unsignedInteger(try readArgument(additionalInformation))
        case 1:
            return .negativeInteger(try readArgument(additionalInformation))
        case 2:
            return .byteString(try readByteString(additionalInformation))
        case 3:
            return try decodeTextString(additionalInformation)
        case 4:
            return try decodeArray(additionalInformation, depth: depth)
        case 5:
            return try decodeMap(additionalInformation, depth: depth)
        case 7:
            return try decodeSimpleValue(additionalInformation)
        default:
            throw .unsupportedMajorType(majorType)
        }
    }

    private mutating func readByteString(_ additionalInformation: UInt8) throws(CBORError) -> Data {
        let length = try readLength(additionalInformation)
        return try readBytes(count: length)
    }

    private mutating func decodeTextString(_ additionalInformation: UInt8) throws(CBORError) -> CBORValue {
        guard let string = String(data: try readByteString(additionalInformation), encoding: .utf8) else {
            throw .invalidUTF8
        }
        return .textString(string)
    }

    private mutating func decodeArray(_ additionalInformation: UInt8, depth: Int) throws(CBORError) -> CBORValue {
        let count = try readLength(additionalInformation)
        var elements: [CBORValue] = []
        for _ in 0..<count {
            elements.append(try decodeValue(depth: depth + 1))
        }
        return .array(elements)
    }

    private mutating func decodeMap(_ additionalInformation: UInt8, depth: Int) throws(CBORError) -> CBORValue {
        let count = try readLength(additionalInformation)
        var entries: [CBORValue: CBORValue] = [:]
        for _ in 0..<count {
            let key = try decodeValue(depth: depth + 1)
            let value = try decodeValue(depth: depth + 1)
            guard entries.updateValue(value, forKey: key) == nil else {
                throw .duplicateMapKey
            }
        }
        return .map(entries)
    }

    private func decodeSimpleValue(_ additionalInformation: UInt8) throws(CBORError) -> CBORValue {
        switch additionalInformation {
        case 20:
            .boolean(false)
        case 21:
            .boolean(true)
        case 22:
            .null
        default:
            throw .unsupportedSimpleValue(additionalInformation)
        }
    }

    private mutating func readLength(_ additionalInformation: UInt8) throws(CBORError) -> Int {
        let length = try readArgument(additionalInformation)
        guard length <= UInt64(remainingByteCount) else {
            throw .unexpectedEndOfData
        }
        return Int(length)
    }

    private mutating func readArgument(_ additionalInformation: UInt8) throws(CBORError) -> UInt64 {
        switch additionalInformation {
        case 0..<24:
            return UInt64(additionalInformation)
        case 24:
            return try readUnsignedInteger(byteCount: 1)
        case 25:
            return try readUnsignedInteger(byteCount: 2)
        case 26:
            return try readUnsignedInteger(byteCount: 4)
        case 27:
            return try readUnsignedInteger(byteCount: 8)
        default:
            throw .unsupportedAdditionalInformation(additionalInformation)
        }
    }

    private mutating func readUnsignedInteger(byteCount: Int) throws(CBORError) -> UInt64 {
        try readBytes(count: byteCount).reduce(0) { $0 << 8 | UInt64($1) }
    }

    private mutating func readByte() throws(CBORError) -> UInt8 {
        guard offset < data.endIndex else {
            throw .unexpectedEndOfData
        }
        defer { offset += 1 }
        return data[offset]
    }

    private mutating func readBytes(count: Int) throws(CBORError) -> Data {
        guard count <= remainingByteCount else {
            throw .unexpectedEndOfData
        }
        defer { offset += count }
        return Data(data[offset..<offset + count])
    }
}
