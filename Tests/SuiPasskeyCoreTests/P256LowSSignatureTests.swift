import CryptoKit
import Foundation
@testable import SuiPasskeyCore
import SuiFoundation
import SuiPasskeyTestSupport
import Testing

@Suite("P-256 low-S signature", .tags(.security))
struct P256LowSSignatureTests {
    @Test("Normalizes DER signatures to low S", .tags(.conformance), arguments: ConformanceVectors.shared.signing)
    func normalizesToLowS(vector: SigningVector) throws {
        let signature = try P256LowSSignature(derRepresentation: vector.derSignature)

        #expect(signature.rawRepresentation == vector.normalizedSignature)
    }

    @Test("Rejects raw signatures with a high S")
    func rejectsHighSRawSignature() throws {
        let vector = try #require(ConformanceVectors.shared.signing.first { $0.name == "transactionHighS" })
        let highS = try P256.Signing.ECDSASignature(derRepresentation: vector.derSignature).rawRepresentation

        #expect(throws: PasskeyError.invalidSignatureEncoding) {
            try P256LowSSignature(rawRepresentation: highS)
        }
    }

    @Test("Rejects malformed DER")
    func rejectsMalformedDER() {
        #expect(throws: PasskeyError.invalidSignatureEncoding) {
            try P256LowSSignature(derRepresentation: Data([0x30, 0x00]))
        }
    }

    @Test("Rejects DER scalars outside [1, n - 1]", arguments: P256LowSSignatureTests.outOfRangeScalars)
    func rejectsOutOfRangeDERScalars(scalars: ScalarPair) {
        let der = ECDSASignatureDER.encode(scalarR: scalars.scalarR, scalarS: scalars.scalarS)

        #expect(throws: PasskeyError.invalidSignatureEncoding) {
            try P256LowSSignature(derRepresentation: der)
        }
    }

    @Test("Rejects raw scalars outside [1, n - 1]", arguments: P256LowSSignatureTests.outOfRangeScalars)
    func rejectsOutOfRangeRawScalars(scalars: ScalarPair) {
        #expect(throws: PasskeyError.invalidSignatureEncoding) {
            try P256LowSSignature(rawRepresentation: scalars.scalarR + scalars.scalarS)
        }
    }

    @Test("Accepts the largest low S and the largest r as they are")
    func acceptsUpperBounds() throws {
        let raw = Self.curveOrderMinusOne + Self.halfCurveOrder
        let der = ECDSASignatureDER.encode(scalarR: Self.curveOrderMinusOne, scalarS: Self.halfCurveOrder)

        #expect(try P256LowSSignature(rawRepresentation: raw).rawRepresentation == raw)
        #expect(try P256LowSSignature(derRepresentation: der).rawRepresentation == raw)
    }

    @Test("Rejects a raw S just above half the group order")
    func rejectsRawSAboveHalfOrder() {
        #expect(throws: PasskeyError.invalidSignatureEncoding) {
            try P256LowSSignature(rawRepresentation: Self.one + Self.halfCurveOrderPlusOne)
        }
    }

    @Test("Normalizes a high DER S to n - s", arguments: P256LowSSignatureTests.highSNormalizations)
    func normalizesHighDERScalar(normalization: Normalization) throws {
        let der = ECDSASignatureDER.encode(scalarR: Self.one, scalarS: normalization.scalarS)

        #expect(try P256LowSSignature(derRepresentation: der).rawRepresentation == Self.one + normalization.expectedS)
    }

    @Test("Rejects raw signatures of the wrong length", arguments: [0, 63, 65])
    func rejectsWrongRawLength(length: Int) {
        #expect(throws: PasskeyError.invalidSignatureEncoding) {
            try P256LowSSignature(rawRepresentation: Data(repeating: 0x01, count: length))
        }
    }
}

extension P256LowSSignatureTests {
    struct ScalarPair: Sendable, CustomStringConvertible {
        let name: String
        let scalarR: Data
        let scalarS: Data

        var description: String {
            name
        }
    }

    struct Normalization: Sendable, CustomStringConvertible {
        let name: String
        let scalarS: Data
        let expectedS: Data

        var description: String {
            name
        }
    }

    private static let one = Data(repeating: 0, count: 31) + Data([0x01])
    private static let zero = Data(repeating: 0, count: 32)
    private static let curveOrder = hex("FFFFFFFF00000000FFFFFFFFFFFFFFFFBCE6FAADA7179E84F3B9CAC2FC632551")
    private static let curveOrderPlusOne = hex("FFFFFFFF00000000FFFFFFFFFFFFFFFFBCE6FAADA7179E84F3B9CAC2FC632552")
    private static let curveOrderMinusOne = hex("FFFFFFFF00000000FFFFFFFFFFFFFFFFBCE6FAADA7179E84F3B9CAC2FC632550")
    private static let halfCurveOrder = hex("7FFFFFFF800000007FFFFFFFFFFFFFFFDE737D56D38BCF4279DCE5617E3192A8")
    private static let halfCurveOrderPlusOne = hex("7FFFFFFF800000007FFFFFFFFFFFFFFFDE737D56D38BCF4279DCE5617E3192A9")
    private static let maximum = Data(repeating: 0xFF, count: 32)

    static let highSNormalizations: [Normalization] = [
        Normalization(name: "s = n - 1", scalarS: curveOrderMinusOne, expectedS: one),
        Normalization(name: "s = n / 2 + 1", scalarS: halfCurveOrderPlusOne, expectedS: halfCurveOrder),
    ]

    static let outOfRangeScalars: [ScalarPair] = [
        ScalarPair(name: "s = n", scalarR: one, scalarS: curveOrder),
        ScalarPair(name: "s = n + 1", scalarR: one, scalarS: curveOrderPlusOne),
        ScalarPair(name: "s = 2^256 - 1", scalarR: one, scalarS: maximum),
        ScalarPair(name: "s = 0", scalarR: one, scalarS: zero),
        ScalarPair(name: "r = 0", scalarR: zero, scalarS: one),
        ScalarPair(name: "r = n", scalarR: curveOrder, scalarS: one),
        ScalarPair(name: "r = 2^256 - 1", scalarR: maximum, scalarS: one),
    ]

    private static func hex(_ string: String) -> Data {
        guard let data = Data(hexString: string), data.count == UInt256.byteCount else {
            preconditionFailure("Invalid 32-byte scalar fixture: \(string)")
        }
        return data
    }
}
