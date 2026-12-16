#if compiler(>=6.2)
import Foundation

/// A source of ML-DSA-65 signatures for a Sui account or a multisig committee member.
///
/// A conforming type only signs digests, so a key held elsewhere, such as in a hardware token, can conform;
/// ``sign(_:)`` builds the Sui signature and checks it before returning it.
@available(iOS 26, macOS 26, visionOS 26, *)
public protocol MLDSA65Signing: Sendable {
    /// The key that signs.
    var publicKey: MLDSA65PublicKey { get }

    /// Returns the FIPS 204 signature of `digest` under an empty context.
    func signature(for digest: Data) async throws -> Data
}

@available(iOS 26, macOS 26, visionOS 26, *)
extension MLDSA65Signing {
    /// The Sui address of the key on its own.
    public var address: SuiAddress {
        publicKey.suiAddress
    }

    /// Signs BCS-serialized `TransactionData`.
    public func signTransaction(_ transactionData: Data) async throws -> MLDSA65Signature {
        try await sign(.transaction(transactionData))
    }

    /// Signs an arbitrary personal message.
    public func signPersonalMessage(_ message: Data) async throws -> MLDSA65Signature {
        try await sign(.personalMessage(message))
    }

    /// Signs the intent digest and verifies the result against ``publicKey`` before returning it.
    ///
    /// - Throws: ``PasskeyError/malformedMLDSA65Signature`` or ``PasskeyError/invalidSignature`` when the key
    ///   returns a signature that does not verify, or the error the key raised.
    public func sign(_ message: IntentMessage) async throws -> MLDSA65Signature {
        let rawSignature = try await signature(for: message.digest)
        let signature = try MLDSA65Signature(rawRepresentation: rawSignature, publicKey: publicKey)
        try signature.verify(message, signer: address)
        return signature
    }
}
#endif
