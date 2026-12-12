import CryptoKit
import Foundation
@testable import SuiPasskeyCore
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
}
