internal import CryptoKit
internal import SuiFoundation
import Foundation

/// A Sui passkey signature as defined by SIP-9.
public struct PasskeySignature: Equatable, Sendable {
    public let authenticatorData: Data
    public let clientDataJSON: String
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
            userSignature.count == 1 + P256LowSSignature.length + PasskeyPublicKey.compressedLength,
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

    /// The base64 form accepted by Sui RPC and GraphQL endpoints.
    public var base64EncodedString: String {
        serializedRepresentation.base64EncodedString()
    }

    /// Returns whether the signature authorizes `message` for this public key.
    public func isValid(for message: IntentMessage) -> Bool {
        (try? validate(challenge: message.digest)) != nil
    }

    func validate(challenge: Data) throws(PasskeyError) {
        let clientDataBytes = Data(clientDataJSON.utf8)
        let clientData = try CollectedClientData(json: clientDataBytes)
        try clientData.validate(ceremony: .authentication, expectedChallenge: challenge)
        let signedMessage = authenticatorData + Data(SHA256.hash(data: clientDataBytes))
        guard publicKey.isValidSignature(signature, for: signedMessage) else {
            throw .invalidSignature
        }
    }

    private var userSignature: Data {
        Data([SignatureScheme.secp256r1.rawValue]) + signature.rawRepresentation + publicKey.compressedRepresentation
    }
}
