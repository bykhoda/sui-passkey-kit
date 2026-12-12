import Foundation
@testable import SuiPasskeyCore
import SuiPasskeyTestSupport
import Testing

@Suite("COSE public key", .tags(.security))
struct COSEKeyTests {
    private static let uncompressedKey = ConformanceVectors.shared.publicKey.uncompressed
    private static let xCoordinate = uncompressedKey.dropFirst().prefix(32)
    private static let yCoordinate = uncompressedKey.suffix(32)

    @Test("Decodes an ES256 key", .tags(.conformance))
    func decodesES256Key() throws {
        let key = try COSEKey(cbor: Self.decode(Self.encodeKey()))

        #expect(key.x963Representation == Self.uncompressedKey)
    }

    @Test("Rejects keys that are not EC2 P-256 ES256", arguments: COSEKeyTests.unsupportedKeys)
    func rejectsUnsupportedKey(key: Fixture) throws {
        let value = try Self.decode(key.bytes)

        #expect(throws: PasskeyError.unsupportedPublicKeyAlgorithm) {
            try COSEKey(cbor: value)
        }
    }

    @Test("Rejects malformed coordinates", arguments: COSEKeyTests.malformedCoordinates)
    func rejectsMalformedCoordinates(key: Fixture) throws {
        let value = try Self.decode(key.bytes)

        #expect(throws: PasskeyError.invalidPublicKey) {
            try COSEKey(cbor: value)
        }
    }

    @Test("Rejects a point that is not on the curve")
    func rejectsPointOffCurve() throws {
        let offCurveY = Self.yCoordinate.replacingByte(at: 31, with: Self.yCoordinate.last.map { $0 ^ 0x01 } ?? 0)
        let key = try COSEKey(cbor: Self.decode(Self.encodeKey(yCoordinate: offCurveY)))

        #expect(throws: PasskeyError.invalidPublicKey) {
            try PasskeyPublicKey(coseKey: key)
        }
    }
}

extension COSEKeyTests {
    struct Fixture: Sendable, CustomStringConvertible {
        let name: String
        let bytes: Data

        var description: String {
            name
        }
    }

    static let unsupportedKeys: [Fixture] = [
        Fixture(name: "OKP key type", bytes: encodeKey(keyType: 0x01)),
        Fixture(name: "EdDSA algorithm", bytes: encodeKey(algorithm: 0x27)),
        Fixture(name: "P-384 curve", bytes: encodeKey(curve: 0x02)),
        Fixture(name: "key type that is not an integer", bytes: encodeKey(keyType: 0x60)),
    ]

    static let malformedCoordinates: [Fixture] = [
        Fixture(name: "short x", bytes: encodeKey(xCoordinate: xCoordinate.dropLast())),
        Fixture(name: "long y", bytes: encodeKey(yCoordinate: yCoordinate + Data([0x00]))),
        Fixture(name: "x as a text string", bytes: encodeKey(xCoordinate: Data(repeating: 0x41, count: 32), xCoordinateHeader: 0x78)),
    ]

    private static func encodeKey(
        keyType: UInt8 = 0x02,
        algorithm: UInt8 = 0x26,
        curve: UInt8 = 0x01,
        xCoordinate: Data = xCoordinate,
        xCoordinateHeader: UInt8 = 0x58,
        yCoordinate: Data = yCoordinate
    ) -> Data {
        Data([0xA5, 0x01, keyType, 0x03, algorithm, 0x20, curve])
            + Data([0x21, xCoordinateHeader, UInt8(xCoordinate.count)]) + xCoordinate
            + Data([0x22, 0x58, UInt8(yCoordinate.count)]) + yCoordinate
    }

    private static func decode(_ bytes: Data) throws -> CBORValue {
        var decoder = CBORDecoder(data: bytes)
        return try decoder.decodeValue()
    }
}
