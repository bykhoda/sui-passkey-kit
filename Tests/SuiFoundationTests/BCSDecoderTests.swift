import Foundation
import SuiFoundation
import SuiPasskeyTestSupport
import Testing

@Suite("BCS decoder")
struct BCSDecoderTests {
    @Test("Decodes reference ULEB128 values", arguments: ConformanceVectors.shared.uleb128)
    func decodesULEB128(vector: ULEB128Vector) throws {
        var decoder = BCSDecoder(data: vector.encoded)

        #expect(try decoder.decodeULEB128() == vector.value)
        #expect(decoder.isAtEnd)
    }

    @Test("Round-trips byte vectors and strings")
    func roundTripsEncodedValues() throws {
        var encoder = BCSEncoder()
        encoder.encode(byteVector: Data([1, 2, 3]))
        encoder.encode(string: "passkey")
        var decoder = BCSDecoder(data: encoder.data)

        #expect(try decoder.decodeByteVector() == Data([1, 2, 3]))
        #expect(try decoder.decodeString() == "passkey")
        #expect(decoder.isAtEnd)
    }

    @Test(
        "Rejects malformed ULEB128",
        arguments: [
            (Data([0x80]), BCSError.unexpectedEndOfData),
            (Data([0x80, 0x00]), .nonCanonicalULEB128),
            (Data([0xFF, 0xFF, 0xFF, 0xFF, 0x7F]), .malformedULEB128),
            (Data([0x80, 0x80, 0x80, 0x80, 0x80, 0x01]), .malformedULEB128),
        ]
    )
    func rejectsMalformedULEB128(input: Data, expectedError: BCSError) {
        #expect(throws: expectedError) {
            var decoder = BCSDecoder(data: input)
            _ = try decoder.decodeULEB128()
        }
    }

    @Test("Decodes little-endian u16 values", arguments: [UInt16(0), 1, 0x0102, .max])
    func decodesUInt16(value: UInt16) throws {
        var encoder = BCSEncoder()
        encoder.encode(uint16: value)
        var decoder = BCSDecoder(data: encoder.data)

        #expect(try decoder.decodeUInt16() == value)
        #expect(decoder.isAtEnd)
    }

    @Test("Rejects a u16 shorter than two bytes")
    func rejectsTruncatedUInt16() {
        #expect(throws: BCSError.unexpectedEndOfData) {
            var decoder = BCSDecoder(data: Data([0xFF]))
            _ = try decoder.decodeUInt16()
        }
    }

    @Test("Decodes little-endian u64 values", arguments: [UInt64(0), 1, 0x0102_0304_0506_0708, .max])
    func decodesUInt64(value: UInt64) throws {
        var encoder = BCSEncoder()
        encoder.encode(uint64: value)
        var decoder = BCSDecoder(data: encoder.data)

        #expect(try decoder.decodeUInt64() == value)
        #expect(decoder.isAtEnd)
    }

    @Test("Rejects a u64 shorter than eight bytes")
    func rejectsTruncatedUInt64() {
        #expect(throws: BCSError.unexpectedEndOfData) {
            var decoder = BCSDecoder(data: Data(repeating: 0xFF, count: 7))
            _ = try decoder.decodeUInt64()
        }
    }

    @Test("Rejects a vector longer than the remaining data")
    func rejectsTruncatedVector() {
        #expect(throws: BCSError.unexpectedEndOfData) {
            var decoder = BCSDecoder(data: Data([0x05, 0x01]))
            _ = try decoder.decodeByteVector()
        }
    }

    @Test("Rejects vectors longer than the BCS sequence limit")
    func rejectsOverlongSequence() {
        let lengthAboveLimit = Data([0x80, 0x80, 0x80, 0x80, 0x08])

        #expect(throws: BCSError.sequenceTooLong) {
            var decoder = BCSDecoder(data: lengthAboveLimit)
            _ = try decoder.decodeByteVector()
        }
    }

    @Test("Keeps a leading byte order mark")
    func keepsByteOrderMark() throws {
        let stringBytes = Data([0xEF, 0xBB, 0xBF, 0x7B, 0x7D])
        var decoder = BCSDecoder(data: Data([UInt8(stringBytes.count)]) + stringBytes)

        #expect(try Data(decoder.decodeString().utf8) == stringBytes)
    }

    @Test("Rejects strings that are not UTF-8")
    func rejectsInvalidUTF8() {
        #expect(throws: BCSError.invalidUTF8) {
            var decoder = BCSDecoder(data: Data([0x01, 0xFF]))
            _ = try decoder.decodeString()
        }
    }
}
