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

    private static let one = Data(repeating: 0, count: 31) + Data([0x01])
    private static let zero = Data(repeating: 0, count: 32)
    private static let curveOrder = hex("FFFFFFFF00000000FFFFFFFFFFFFFFFFBCE6FAADA7179E84F3B9CAC2FC632551")
    private static let curveOrderPlusOne = hex("FFFFFFFF00000000FFFFFFFFFFFFFFFFBCE6FAADA7179E84F3B9CAC2FC632552")
    private static let maximum = Data(repeating: 0xFF, count: 32)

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
        Data(hexString: string) ?? Data()
    }
}
