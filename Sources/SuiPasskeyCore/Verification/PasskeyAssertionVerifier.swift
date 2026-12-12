import Foundation

/// Validates an assertion ceremony and converts it into a Sui passkey signature.
public struct PasskeyAssertionVerifier: Sendable {
    public let relyingPartyID: String

    public init(relyingPartyID: String) {
        self.relyingPartyID = relyingPartyID
    }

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
