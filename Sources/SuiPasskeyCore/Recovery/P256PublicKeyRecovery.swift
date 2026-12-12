import Foundation

/// SEC 1 v2, section 4.1.6.
struct P256PublicKeyRecovery: Sendable {
    private let curve: P256Curve

    init(curve: P256Curve = .shared) {
        self.curve = curve
    }

    func candidates(for assertion: PasskeyAssertion) throws(PasskeyError) -> Set<PasskeyPublicKey> {
        let signature = try P256LowSSignature(derRepresentation: assertion.signature)
        let message = WebAuthnSignedMessage(
            authenticatorData: assertion.authenticatorData,
            clientDataJSON: assertion.clientDataJSON
        )
        return candidates(for: signature, digest: message.digest)
    }

    func candidates(for signature: P256LowSSignature, digest: Data) -> Set<PasskeyPublicKey> {
        let scalars = curve.scalars
        let inverseR = scalars.inverse(scalars.element(signature.scalarR))
        let messageScalar = scalars.element(UInt256(bigEndianBytes: digest))
        let generatorFactor = scalars.integer(scalars.negate(scalars.multiply(messageScalar, inverseR)))
        let pointFactor = scalars.integer(scalars.multiply(scalars.element(signature.scalarS), inverseR))
        let generatorTerm = curve.multiply(curve.generator, by: generatorFactor)

        var keys: Set<PasskeyPublicKey> = []
        for x in xCoordinates(for: signature.scalarR) {
            for hasOddY in [false, true] {
                guard let point = curve.point(x: x, hasOddY: hasOddY) else {
                    continue
                }
                let key = curve.add(generatorTerm, curve.multiply(point, by: pointFactor))
                guard
                    let compressed = curve.compressedRepresentation(of: key),
                    let publicKey = try? PasskeyPublicKey(compressedRepresentation: compressed)
                else {
                    continue
                }
                keys.insert(publicKey)
            }
        }
        return keys
    }

    private func xCoordinates(for scalarR: UInt256) -> [UInt256] {
        let (shifted, overflow) = scalarR.addingReportingOverflow(P256Curve.order)
        return overflow ? [scalarR] : [scalarR, shifted]
    }
}
