import CryptoKit
import Foundation
@testable import SuiPasskeyCore
import SuiFoundation
import Testing

@Suite("P-256 curve")
struct P256CurveTests {
    private let curve = P256Curve.shared

    @Test("Compresses the generator to its SEC 2 encoding")
    func compressesGenerator() {
        let expected = Data(hexString: "036b17d1f2e12c4247f8bce6e563a440f277037d812deb33a0f4a13945d898c296")

        #expect(curve.compressedRepresentation(of: curve.generator) == expected)
    }

    @Test("Matches CryptoKit public keys for random scalars", arguments: 0..<8)
    func matchesCryptoKitScalarMultiplication(iteration: Int) {
        let privateKey = P256.Signing.PrivateKey()
        let scalar = UInt256(bigEndianBytes: privateKey.rawRepresentation)

        let point = curve.multiply(curve.generator, by: scalar)

        #expect(curve.compressedRepresentation(of: point) == privateKey.publicKey.compressedRepresentation)
    }

    @Test("Reaches infinity at the group order")
    func reachesInfinityAtOrder() {
        let beforeOrder = curve.multiply(curve.generator, by: P256Curve.order - .one)
        let negatedGenerator = curve.point(x: Self.generatorX, hasOddY: false)

        #expect(curve.isInfinity(curve.multiply(curve.generator, by: P256Curve.order)))
        #expect(curve.isInfinity(curve.add(beforeOrder, curve.generator)))
        #expect(curve.compressedRepresentation(of: beforeOrder) == negatedGenerator.flatMap(curve.compressedRepresentation))
    }

    @Test("Doubles a point when adding it to itself")
    func addsEqualPointsByDoubling() {
        let generator = curve.compressedRepresentation(of: curve.generator)
        let doubled = curve.compressedRepresentation(of: curve.multiply(curve.generator, by: UInt256(words: [0, 0, 0, 2])))

        #expect(curve.compressedRepresentation(of: curve.add(curve.generator, curve.generator)) == doubled)
        #expect(curve.compressedRepresentation(of: curve.add(curve.infinity, curve.generator)) == generator)
        #expect(curve.isInfinity(curve.double(curve.infinity)))
    }

    @Test("Has no encoding for the point at infinity")
    func doesNotCompressInfinity() {
        #expect(curve.compressedRepresentation(of: curve.infinity) == nil)
    }

    @Test("Decompresses exactly the x-coordinates CryptoKit accepts", arguments: 0..<24)
    func decompressesLikeCryptoKit(offset: Int) {
        let x = UInt256(words: [0, 0, 0, UInt64(offset)])

        for hasOddY in [false, true] {
            let encoding = Data([hasOddY ? 0x03 : 0x02]) + x.bigEndianBytes
            let reference = try? P256.Signing.PublicKey(compressedRepresentation: encoding)

            let point = curve.point(x: x, hasOddY: hasOddY)

            #expect(point.flatMap(curve.compressedRepresentation) == reference?.compressedRepresentation)
        }
    }

    @Test("Rejects x-coordinates outside the field")
    func rejectsCoordinatesOutsideField() {
        #expect(curve.point(x: curve.field.modulus, hasOddY: false) == nil)
        #expect(curve.point(x: UInt256(words: [.max, .max, .max, .max]), hasOddY: true) == nil)
    }

    private static let generatorX = UInt256(
        words: [0x6B17_D1F2_E12C_4247, 0xF8BC_E6E5_63A4_40F2, 0x7703_7D81_2DEB_33A0, 0xF4A1_3945_D898_C296]
    )
}
