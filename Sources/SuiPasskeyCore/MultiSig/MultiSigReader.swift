internal import SuiFoundation
import Foundation

struct MultiSigReader {
    private var decoder: BCSDecoder

    init(data: Data) {
        decoder = BCSDecoder(data: data)
    }

    var isAtEnd: Bool {
        decoder.isAtEnd
    }

    mutating func readByte() throws(PasskeyError) -> UInt8 {
        try read { decoder throws(BCSError) in
            try decoder.decodeByte()
        }
    }

    mutating func readUInt16() throws(PasskeyError) -> UInt16 {
        try read { decoder throws(BCSError) in
            try decoder.decodeUInt16()
        }
    }

    mutating func readCount(maximum: Int) throws(PasskeyError) -> Int {
        let count = try read { decoder throws(BCSError) in
            try decoder.decodeULEB128()
        }
        guard count <= maximum else {
            throw .malformedMultiSigSignature
        }
        return count
    }

    mutating func readVariant() throws(PasskeyError) -> MultiSigMemberVariant {
        let index = try read { decoder throws(BCSError) in
            try decoder.decodeULEB128()
        }
        guard let variant = MultiSigMemberVariant(rawValue: index) else {
            throw .unsupportedPublicKeyAlgorithm
        }
        return variant
    }

    mutating func readBytes(count: Int) throws(PasskeyError) -> Data {
        try read { decoder throws(BCSError) in
            try decoder.decodeRawBytes(count: count)
        }
    }

    mutating func readByteVector() throws(PasskeyError) -> Data {
        try read { decoder throws(BCSError) in
            try decoder.decodeByteVector()
        }
    }

    private mutating func read<Value>(_ decode: (inout BCSDecoder) throws(BCSError) -> Value) throws(PasskeyError) -> Value {
        do {
            return try decode(&decoder)
        } catch {
            throw .malformedMultiSigSignature
        }
    }
}
