internal import CryptoKit
import Foundation

struct P256LowSSignature: Equatable, Sendable {
    static let length = 64

    private static let scalarLength = 32
    private static let curveOrder = UInt256(
        words: [0xFFFF_FFFF_0000_0000, 0xFFFF_FFFF_FFFF_FFFF, 0xBCE6_FAAD_A717_9E84, 0xF3B9_CAC2_FC63_2551]
    )
    private static let halfCurveOrder = UInt256(
        words: [0x7FFF_FFFF_8000_0000, 0x7FFF_FFFF_FFFF_FFFF, 0xDE73_7D56_D38B_CF42, 0x79DC_E561_7E31_92A8]
    )

    let rawRepresentation: Data

    init(derRepresentation: Data) throws(PasskeyError) {
        guard let signature = try? P256.Signing.ECDSASignature(derRepresentation: derRepresentation) else {
            throw .invalidSignatureEncoding
        }
        let raw = signature.rawRepresentation
        let scalarS = UInt256(bigEndianBytes: raw.suffix(Self.scalarLength))
        let lowS = scalarS > Self.halfCurveOrder ? Self.curveOrder - scalarS : scalarS
        rawRepresentation = Data(raw.prefix(Self.scalarLength)) + lowS.bigEndianBytes
    }

    init(rawRepresentation: Data) throws(PasskeyError) {
        guard
            rawRepresentation.count == Self.length,
            UInt256(bigEndianBytes: rawRepresentation.suffix(Self.scalarLength)) <= Self.halfCurveOrder
        else {
            throw .invalidSignatureEncoding
        }
        self.rawRepresentation = Data(rawRepresentation)
    }
}
