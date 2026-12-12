internal import CryptoKit
internal import SuiFoundation
import Foundation

/// A Sui passkey signature as defined by SIP-9.
///
/// Serialized as `0x06 || BCS(PasskeyAuthenticator)`, where the user signature inside is
/// `0x02 || r || s || compressed public key`.
public struct PasskeySignature: Equatable, Sendable {
    private static let userSignatureLength = 1 + P256LowSSignature.length + PasskeyPublicKey.compressedLength

    /// The WebAuthn authenticator data that the passkey signed.
    public let authenticatorData: Data
    /// The WebAuthn client data whose challenge is the intent digest.
    public let clientDataJSON: String
    /// The key that produced the signature, as carried inside it. Untrusted until checked against the expected signer.
    public let publicKey: PasskeyPublicKey

    let signature: P256LowSSignature

    init(authenticatorData: Data, clientDataJSON: String, signature: P256LowSSignature, publicKey: PasskeyPublicKey) {
        self.authenticatorData = authenticatorData
        self.clientDataJSON = clientDataJSON
        self.signature = signature
        self.publicKey = publicKey
    }

    /// Parses a serialized signature in the `flag || BCS(PasskeyAuthenticator)` format.
    public init(serializedRepresentation: Data) throws(PasskeyError) {
        var decoder = BCSDecoder(data: serializedRepresentation)
        let flag: UInt8
        let authenticatorData: Data
        let clientDataJSON: String
        let userSignature: Data
        do {
            flag = try decoder.decodeByte()
            authenticatorData = try decoder.decodeByteVector()
            clientDataJSON = try decoder.decodeString()
            userSignature = try decoder.decodeByteVector()
        } catch {
            throw .malformedPasskeySignature
        }
        guard
            flag == SignatureScheme.passkey.rawValue,
            decoder.isAtEnd,
            userSignature.count == Self.userSignatureLength,
            userSignature.first == SignatureScheme.secp256r1.rawValue
        else {
            throw .malformedPasskeySignature
        }
        let signature = try P256LowSSignature(
            rawRepresentation: Data(userSignature.dropFirst().prefix(P256LowSSignature.length))
        )
        let publicKey = try PasskeyPublicKey(
            compressedRepresentation: Data(userSignature.suffix(PasskeyPublicKey.compressedLength))
        )
        self.init(
            authenticatorData: authenticatorData,
            clientDataJSON: clientDataJSON,
            signature: signature,
            publicKey: publicKey
        )
    }

    /// The bytes submitted to Sui alongside a transaction.
    public var serializedRepresentation: Data {
        var encoder = BCSEncoder()
        encoder.encode(byte: SignatureScheme.passkey.rawValue)
        encoder.encode(byteVector: authenticatorData)
        encoder.encode(string: clientDataJSON)
        encoder.encode(byteVector: userSignature)
        return encoder.data
    }

    private var userSignature: Data {
        Data([SignatureScheme.secp256r1.rawValue]) + signature.rawRepresentation + publicKey.compressedRepresentation
    }

    /// The base64 form accepted by Sui RPC and GraphQL endpoints.
    public func base64EncodedString() -> String {
        serializedRepresentation.base64EncodedString()
    }

    /// Checks that `signer` produced this signature over `message`.
    ///
    /// Performs the checks a Sui validator applies: the carried public key must derive `signer`,
    /// the client data must be a `webauthn.get` ceremony over the intent digest, and the ECDSA
    /// signature must cover the authenticator data and the client data hash. The relying party and the
    /// user presence flags are not inspected, as on chain; use ``PasskeyAssertionVerifier`` for a fresh ceremony.
    public func verify(_ message: IntentMessage, signer: SuiAddress) throws(PasskeyError) {
        guard publicKey.suiAddress == signer else {
            throw .signerMismatch
        }
        try validate(challenge: message.digest)
    }

    /// Returns whether `signer` produced this signature over `message`. See ``verify(_:signer:)``.
    public func isValid(for message: IntentMessage, signer: SuiAddress) -> Bool {
        (try? verify(message, signer: signer)) != nil
    }

    func validate(challenge: Data) throws(PasskeyError) {
        let clientDataBytes = Data(clientDataJSON.utf8)
        let clientData = try CollectedClientData(json: clientDataBytes)
        try clientData.validate(ceremony: .authentication, expectedChallenge: challenge)
        let signedMessage = WebAuthnSignedMessage(authenticatorData: authenticatorData, clientDataJSON: clientDataBytes)
        guard publicKey.isValidSignature(signature, for: signedMessage.rawValue) else {
            throw .invalidSignature
        }
    }
}
