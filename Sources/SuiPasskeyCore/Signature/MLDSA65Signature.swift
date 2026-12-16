internal import CryptoKit
import Foundation

/// A Sui ML-DSA-65 signature, serialized as `0x07 || signature || public key`.
///
/// The key signs the BLAKE2b-256 digest of the intent message with an empty FIPS 204 context.
public struct MLDSA65Signature: Equatable, Sendable {
    /// The length of a FIPS 204 ML-DSA-65 signature.
    public static let rawLength = 3309

    private static let serializedLength = 1 + rawLength + MLDSA65PublicKey.rawLength

    /// The FIPS 204 signature.
    public let rawRepresentation: Data
    /// The key that produced the signature, as carried inside it. Untrusted until checked against the expected signer.
    public let publicKey: MLDSA65PublicKey

    /// Creates a signature from a FIPS 204 signature and the key that produced it.
    ///
    /// - Throws: ``PasskeyError/malformedMLDSA65Signature`` when the signature is not ``rawLength`` bytes long.
    public init(rawRepresentation: Data, publicKey: MLDSA65PublicKey) throws(PasskeyError) {
        guard rawRepresentation.count == Self.rawLength else {
            throw .malformedMLDSA65Signature
        }
        self.rawRepresentation = Data(rawRepresentation)
        self.publicKey = publicKey
    }

    /// Parses a serialized signature in the `flag || signature || public key` format.
    ///
    /// - Throws: ``PasskeyError/malformedMLDSA65Signature`` when the flag or the length is wrong.
    public init(serializedRepresentation: Data) throws(PasskeyError) {
        guard
            serializedRepresentation.count == Self.serializedLength,
            serializedRepresentation.first == SignatureScheme.mldsa65.rawValue
        else {
            throw .malformedMLDSA65Signature
        }
        let body = serializedRepresentation.dropFirst()
        try self.init(
            rawRepresentation: Data(body.prefix(Self.rawLength)),
            publicKey: MLDSA65PublicKey(rawRepresentation: Data(body.suffix(MLDSA65PublicKey.rawLength)))
        )
    }

    /// The bytes submitted to Sui alongside a transaction.
    public var serializedRepresentation: Data {
        Data([SignatureScheme.mldsa65.rawValue]) + rawRepresentation + publicKey.rawRepresentation
    }

    /// The base64 form accepted by Sui RPC and GraphQL endpoints.
    public func base64EncodedString() -> String {
        serializedRepresentation.base64EncodedString()
    }
}

#if compiler(>=6.2)
@available(iOS 26, macOS 26, visionOS 26, *)
extension MLDSA65Signature {
    /// Checks that `signer` produced this signature over `message`, as a Sui validator does:
    /// the carried public key must derive `signer` and the signature must verify over the intent digest.
    public func verify(_ message: IntentMessage, signer: SuiAddress) throws(PasskeyError) {
        guard publicKey.suiAddress == signer else {
            throw .signerMismatch
        }
        try validate(digest: message.digest)
    }

    /// Returns whether `signer` produced this signature over `message`. See ``verify(_:signer:)``.
    public func isValid(for message: IntentMessage, signer: SuiAddress) -> Bool {
        (try? verify(message, signer: signer)) != nil
    }

    func validate(digest: Data) throws(PasskeyError) {
        guard
            let key = try? MLDSA65.PublicKey(rawRepresentation: publicKey.rawRepresentation),
            key.isValidSignature(rawRepresentation, for: digest)
        else {
            throw .invalidSignature
        }
    }
}
#endif
