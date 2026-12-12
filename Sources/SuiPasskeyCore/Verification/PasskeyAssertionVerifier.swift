import Foundation

/// Validates an assertion ceremony and converts it into a Sui passkey signature.
public struct PasskeyAssertionVerifier: Sendable {
    /// The domain the passkey must be bound to.
    public let relyingPartyID: String

    public init(relyingPartyID: String) {
        self.relyingPartyID = relyingPartyID
    }

    /// Checks the relying party, user presence and verification, the challenge and the signature of `assertion`.
    ///
    /// The caller is responsible for checking that the assertion comes from the expected credential.
    ///
    /// - Parameters:
    ///   - assertion: The result of the assertion ceremony.
    ///   - challenge: The challenge issued for the ceremony, usually ``IntentMessage/digest``.
    ///   - publicKey: The public key stored for the credential at registration.
    /// - Returns: The signature in the form Sui expects, with its ECDSA signature normalized to low-S.
    public func verify(
        _ assertion: PasskeyAssertion,
        challenge: Data,
        publicKey: PasskeyPublicKey
    ) throws(PasskeyError) -> PasskeySignature {
        let authenticatorData = try AuthenticatorData(rawValue: assertion.authenticatorData)
        try authenticatorData.validate(relyingPartyID: relyingPartyID)

        guard let clientDataJSON = String(data: assertion.clientDataJSON, encoding: .utf8) else {
            throw .malformedClientData
        }
        let signature = try P256LowSSignature(derRepresentation: assertion.signature)
        let passkeySignature = PasskeySignature(
            authenticatorData: assertion.authenticatorData,
            clientDataJSON: clientDataJSON,
            signature: signature,
            publicKey: publicKey
        )
        try passkeySignature.validate(challenge: challenge)
        return passkeySignature
    }
}
