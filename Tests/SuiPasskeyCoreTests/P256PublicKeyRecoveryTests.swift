import CryptoKit
import Foundation
@testable import SuiPasskeyCore
import SuiPasskeyTestSupport
import Testing

@Suite("P-256 public key recovery")
struct P256PublicKeyRecoveryTests {
    private let recovery = P256PublicKeyRecovery()
    private let curve = P256Curve.shared

    @Test("Recovers the candidates of the TS SDK", .tags(.conformance), arguments: ConformanceVectors.shared.signing)
    func matchesTypeScriptCandidates(vector: SigningVector) throws {
        let candidates = try recovery.candidates(for: vector.makeAssertion())

        #expect(Set(candidates.map(\.compressedRepresentation)) == Set(vector.recoveryCandidates))
    }

    @Test("Recovers the signer of random CryptoKit signatures", arguments: 0..<8)
    func recoversRandomSigners(iteration: Int) throws {
        let privateKey = P256.Signing.PrivateKey()
        let message = Data("message \(iteration)".utf8)
        let signature = try P256LowSSignature(derRepresentation: privateKey.signature(for: message).derRepresentation)

        let candidates = recovery.candidates(for: signature, digest: Data(SHA256.hash(data: message)))

        #expect(candidates.contains { $0.compressedRepresentation == privateKey.publicKey.compressedRepresentation })
        #expect((1...4).contains(candidates.count))
    }

    @Test("Uses r + n as the x-coordinate of R when it lies in the field")
    func recoversFromShiftedXCoordinate() throws {
        let shiftedX = try #require(firstCurveXCoordinate(atOrAbove: P256Curve.order))
        let scalarR = shiftedX - P256Curve.order
        let signature = try P256LowSSignature(rawRepresentation: scalarR.bigEndianBytes + UInt256.one.bigEndianBytes)
        let message = Data("shifted".utf8)
        let expectedCount = curve.point(x: scalarR, hasOddY: false) == nil ? 2 : 4

        let candidates = recovery.candidates(for: signature, digest: Data(SHA256.hash(data: message)))

        #expect(candidates.count == expectedCount)
        for candidate in candidates {
            let key = try P256.Signing.PublicKey(compressedRepresentation: candidate.compressedRepresentation)
            let ecdsaSignature = try P256.Signing.ECDSASignature(rawRepresentation: signature.rawRepresentation)

            #expect(key.isValidSignature(ecdsaSignature, for: message))
        }
    }

    @Test("Reduces digests at or above the group order")
    func reducesLargeDigests() throws {
        let vector = try #require(ConformanceVectors.shared.signing.first)
        let signature = try P256LowSSignature(derRepresentation: vector.derSignature)
        let largeDigest = UInt256(words: [.max, .max, .max, .max])

        let candidates = recovery.candidates(for: signature, digest: largeDigest.bigEndianBytes)
        let reducedCandidates = recovery.candidates(for: signature, digest: (largeDigest - P256Curve.order).bigEndianBytes)

        #expect(!candidates.isEmpty)
        #expect(candidates == reducedCandidates)
    }

    @Test("Rejects malformed DER signatures", .tags(.security))
    func rejectsMalformedSignatures() throws {
        let vector = try #require(ConformanceVectors.shared.signing.first)

        #expect(throws: PasskeyError.invalidSignatureEncoding) {
            try recovery.candidates(for: vector.makeAssertion(signature: Data([0x30, 0x00])))
        }
    }

    private func firstCurveXCoordinate(atOrAbove start: UInt256) -> UInt256? {
        var x = start
        for _ in 0..<64 {
            if curve.point(x: x, hasOddY: false) != nil {
                return x
            }
            x = x.addingReportingOverflow(.one).partialValue
        }
        return nil
    }
}
