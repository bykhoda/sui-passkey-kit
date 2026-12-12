internal import CryptoKit
import Foundation

/// A P-256 ECDSA signature in the 64-byte `r || s` form, with `s` in the lower half of the group order.
///
/// Sui rejects high-S signatures to prevent malleability, and both scalars must lie in `[1, n - 1]`
/// (SEC 1 v2, section 4.1.4).
struct P256LowSSignature: Equatable, Sendable {
    static let length = 2 * UInt256.byteCount

    private static let halfCurveOrder = UInt256(
        words: [0x7FFF_FFFF_8000_0000, 0x7FFF_FFFF_FFFF_FFFF, 0xDE73_7D56_D38B_CF42, 0x79DC_E561_7E31_92A8]
    )

    let scalarR: UInt256
    let scalarS: UInt256

    var rawRepresentation: Data {
        scalarR.bigEndianBytes + scalarS.bigEndianBytes
    }

    /// Parses a DER signature as produced by WebAuthn authenticators and normalizes `s` to low-S.
    init(derRepresentation: Data) throws(PasskeyError) {
        guard let signature = try? P256.Signing.ECDSASignature(derRepresentation: derRepresentation) else {
            throw .invalidSignatureEncoding
        }
        let (scalarR, scalarS) = try Self.scalars(of: signature.rawRepresentation)
        self.scalarR = scalarR
        self.scalarS = scalarS > Self.halfCurveOrder ? P256Curve.order - scalarS : scalarS
    }

    /// Parses a raw `r || s` signature, rejecting high-S values.
    init(rawRepresentation: Data) throws(PasskeyError) {
        let (scalarR, scalarS) = try Self.scalars(of: rawRepresentation)
        guard scalarS <= Self.halfCurveOrder else {
            throw .invalidSignatureEncoding
        }
        self.scalarR = scalarR
        self.scalarS = scalarS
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
        scalar != .zero && scalar < P256Curve.order
    }
}
