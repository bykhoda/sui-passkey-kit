internal import CryptoKit
import Foundation

/// A P-256 ECDSA signature in the 64-byte `r || s` form, with `s` in the lower half of the group order.
///
/// Sui rejects high-S signatures to prevent malleability, and both scalars must lie in `[1, n - 1]`
/// (SEC 1 v2, section 4.1.4).
struct P256LowSSignature: Equatable, Sendable {
    static let length = 2 * UInt256.byteCount

    private static let curveOrder = UInt256(
        words: [0xFFFF_FFFF_0000_0000, 0xFFFF_FFFF_FFFF_FFFF, 0xBCE6_FAAD_A717_9E84, 0xF3B9_CAC2_FC63_2551]
    )
    private static let halfCurveOrder = UInt256(
        words: [0x7FFF_FFFF_8000_0000, 0x7FFF_FFFF_FFFF_FFFF, 0xDE73_7D56_D38B_CF42, 0x79DC_E561_7E31_92A8]
    )

    let rawRepresentation: Data

    /// Parses a DER signature as produced by WebAuthn authenticators and normalizes `s` to low-S.
    init(derRepresentation: Data) throws(PasskeyError) {
        guard let signature = try? P256.Signing.ECDSASignature(derRepresentation: derRepresentation) else {
            throw .invalidSignatureEncoding
        }
        let (scalarR, scalarS) = try Self.scalars(of: signature.rawRepresentation)
        let lowS = scalarS > Self.halfCurveOrder ? Self.curveOrder - scalarS : scalarS
        rawRepresentation = scalarR.bigEndianBytes + lowS.bigEndianBytes
    }

    /// Parses a raw `r || s` signature, rejecting high-S values.
    init(rawRepresentation: Data) throws(PasskeyError) {
        let (scalarR, scalarS) = try Self.scalars(of: rawRepresentation)
        guard scalarS <= Self.halfCurveOrder else {
            throw .invalidSignatureEncoding
        }
        self.rawRepresentation = scalarR.bigEndianBytes + scalarS.bigEndianBytes
    }

    private static func scalars(of rawRepresentation: Data) throws(PasskeyError) -> (r: UInt256, s: UInt256) {
        guard rawRepresentation.count == length else {
            throw .invalidSignatureEncoding
        }
        let scalarR = UInt256(bigEndianBytes: rawRepresentation.prefix(UInt256.byteCount))
        let scalarS = UInt256(bigEndianBytes: rawRepresentation.suffix(UInt256.byteCount))
        guard isInScalarRange(scalarR), isInScalarRange(scalarS) else {
            throw .invalidSignatureEncoding
        }
        return (scalarR, scalarS)
    }

    private static func isInScalarRange(_ scalar: UInt256) -> Bool {
        scalar != .zero && scalar < curveOrder
    }
}
