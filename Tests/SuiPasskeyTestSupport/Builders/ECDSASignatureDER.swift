import Foundation

/// Encodes ECDSA scalars as a DER `SEQUENCE { INTEGER r, INTEGER s }` without range checks,
/// so tests can feed out-of-range values to the parser.
public enum ECDSASignatureDER {
    private static let sequenceTag: UInt8 = 0x30
    private static let integerTag: UInt8 = 0x02

    public static func encode(scalarR: Data, scalarS: Data) -> Data {
        let body = encodeInteger(scalarR) + encodeInteger(scalarS)
        return Data([sequenceTag, UInt8(body.count)]) + body
    }

    private static func encodeInteger(_ bigEndianBytes: Data) -> Data {
        var magnitude = Data(bigEndianBytes.drop { $0 == 0 })
        if magnitude.isEmpty || magnitude[magnitude.startIndex] & 0x80 != 0 {
            magnitude.insert(0, at: magnitude.startIndex)
        }
        return Data([integerTag, UInt8(magnitude.count)]) + magnitude
    }
}
