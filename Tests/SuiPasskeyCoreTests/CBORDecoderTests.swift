import Foundation
@testable import SuiPasskeyCore
import SuiPasskeyTestSupport
import Testing

@Suite("CBOR decoder")
struct CBORDecoderTests {
    @Test("Decodes a COSE public key map")
    func decodesCOSEKeyMap() throws {
        let vectors = ConformanceVectors.shared
        var decoder = CBORDecoder(data: vectors.registration.coseKey)
        let value = try decoder.decodeValue()

        #expect(decoder.isAtEnd)
        #expect(value[CBORValue(1)]?.integerValue == 2)
        #expect(value[CBORValue(3)]?.integerValue == -7)
        #expect(value[CBORValue(-2)]?.dataValue == vectors.publicKey.uncompressed.dropFirst().prefix(32))
    }

    @Test("Decodes scalars and containers", arguments: Self.wellFormedCases)
    func decodesValue(input: Data, expected: CBORValue) throws {
        var decoder = CBORDecoder(data: input)

        #expect(try decoder.decodeValue() == expected)
    }

    @Test("Rejects malformed input", arguments: Self.malformedCases)
    func rejectsMalformedInput(input: Data, expectedError: CBORError) {
        #expect(throws: expectedError) {
            var decoder = CBORDecoder(data: input)
            _ = try decoder.decodeValue()
        }
    }

    @Test("Limits nesting depth", .tags(.security))
    func limitsNestingDepth() {
        let deeplyNestedArrays = Data(repeating: 0x81, count: 32) + Data([0x00])

        #expect(throws: CBORError.nestingTooDeep) {
            var decoder = CBORDecoder(data: deeplyNestedArrays)
            _ = try decoder.decodeValue()
        }
    }

    // MARK: - Cases

    private static let wellFormedCases: [(Data, CBORValue)] = [
        (Data([0x00]), .unsignedInteger(0)),
        (Data([0x18, 0x18]), .unsignedInteger(24)),
        (Data([0x19, 0x01, 0x00]), .unsignedInteger(256)),
        (Data([0x1A, 0x00, 0x01, 0x00, 0x00]), .unsignedInteger(65_536)),
        (Data([0x20]), .negativeInteger(0)),
        (Data([0x38, 0x18]), .negativeInteger(24)),
        (Data([0x43, 0x01, 0x02, 0x03]), .byteString(Data([0x01, 0x02, 0x03]))),
        (Data([0x63, 0x66, 0x6D, 0x74]), .textString("fmt")),
        (Data([0x82, 0x01, 0x02]), .array([.unsignedInteger(1), .unsignedInteger(2)])),
        (Data([0xA1, 0x01, 0xF5]), .map([.unsignedInteger(1): .boolean(true)])),
        (Data([0xF4]), .boolean(false)),
        (Data([0xF6]), .null),
    ]

    private static let malformedCases: [(Data, CBORError)] = [
        (Data(), .unexpectedEndOfData),
        (Data([0x43, 0x01]), .unexpectedEndOfData),
        (Data([0x19, 0x01]), .unexpectedEndOfData),
        (Data([0x9B, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF]), .unexpectedEndOfData),
        (Data([0x5F]), .unsupportedAdditionalInformation(31)),
        (Data([0xC0, 0x00]), .unsupportedMajorType(6)),
        (Data([0xF7]), .unsupportedSimpleValue(23)),
        (Data([0x61, 0xFF]), .invalidUTF8),
        (Data([0xA2, 0x01, 0x01, 0x01, 0x02]), .duplicateMapKey),
    ]
}
