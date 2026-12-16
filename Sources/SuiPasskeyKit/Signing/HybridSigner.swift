#if compiler(>=6.2)
import Foundation

/// Signs Sui transactions and personal messages for a ``HybridAccount`` with enough of its keys to reach the threshold.
@available(iOS 26, macOS 26, visionOS 26, *)
public struct HybridSigner: Sendable {
    /// A key of the account that signs.
    public enum Member: Sendable {
        /// The account's passkey.
        case passkey(PasskeySigner)
        /// The account's device key or backup key.
        case mldsa65(any MLDSA65Signing)

        var publicKey: SuiMultiSigPublicKey.PublicKey {
            switch self {
            case .passkey(let signer):
                .passkey(signer.account.publicKey)
            case .mldsa65(let signer):
                .mldsa65(signer.publicKey)
            }
        }

        func validate() throws(PasskeyError) {
            if case .passkey(let signer) = self {
                try signer.validateRelyingParty()
            }
        }

        func signature(for message: IntentMessage) async throws -> SuiMultiSigSignature.Signature {
            switch self {
            case .passkey(let signer):
                try await .passkey(signer.sign(message))
            case .mldsa65(let signer):
                try await .mldsa65(signer.sign(message))
            }
        }
    }

    /// The account the members sign for.
    public let account: HybridAccount

    private let members: [Member]

    /// Creates a signer that asks `members`, in this order, to sign for `account`.
    ///
    /// Pass the passkey and the device key in daily use, or the backup key and whichever of them remains to recover.
    /// The passkey, and a Secure Enclave key with the default access control, each ask the user to confirm a signature.
    ///
    /// - Throws: ``PasskeyError/signerMismatch`` for a member that is not a key of the account,
    ///   ``PasskeyError/malformedMultiSigSignature`` for a key given twice,
    ///   ``PasskeyError/insufficientSignatureWeight`` for too few members,
    ///   or ``PasskeyError/relyingPartyMismatch`` for a passkey whose authenticator serves another relying party.
    public init(account: HybridAccount, members: [Member]) throws(PasskeyError) {
        try account.committee.validate(signers: members.map(\.publicKey))
        for member in members {
            try member.validate()
        }
        self.account = account
        self.members = members
    }

    /// Signs BCS-serialized `TransactionData`.
    public func signTransaction(_ transactionData: Data) async throws -> SuiMultiSigSignature {
        try await sign(.transaction(transactionData))
    }

    /// Signs an arbitrary personal message.
    public func signPersonalMessage(_ message: Data) async throws -> SuiMultiSigSignature {
        try await sign(.personalMessage(message))
    }

    /// Asks each member to sign the intent digest, verifies every signature, and combines them.
    ///
    /// Stops at the first member that fails, without asking the rest.
    public func sign(_ message: IntentMessage) async throws -> SuiMultiSigSignature {
        var signatures: [SuiMultiSigSignature.Signature] = []
        for member in members {
            try Task.checkCancellation()
            try await signatures.append(member.signature(for: message))
        }
        return try SuiMultiSigSignature(combining: signatures, publicKey: account.committee)
    }
}

// MARK: - SuiTransactionSigning

@available(iOS 26, macOS 26, visionOS 26, *)
extension HybridSigner: SuiTransactionSigning {
    var sender: SuiAddress {
        account.address
    }

    func serializedSignature(forTransaction transactionData: Data) async throws -> Data {
        try await signTransaction(transactionData).serializedRepresentation
    }
}
#endif
