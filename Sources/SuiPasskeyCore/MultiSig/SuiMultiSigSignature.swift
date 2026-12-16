internal import SuiFoundation
import Foundation

/// A Sui multisig signature in the upgraded format, serialized as `0x03 || BCS(MultiSig)`.
///
/// It carries the member signatures, a bitmap of the members that signed and the whole committee.
public struct SuiMultiSigSignature: Equatable, Sendable {
    /// A committee member's signature.
    public enum Signature: Equatable, Sendable {
        /// A passkey member's signature.
        case passkey(PasskeySignature)
        /// An ML-DSA-65 member's signature.
        case mldsa65(MLDSA65Signature)

        var publicKey: SuiMultiSigPublicKey.PublicKey {
            switch self {
            case .passkey(let signature):
                .passkey(signature.publicKey)
            case .mldsa65(let signature):
                .mldsa65(signature.publicKey)
            }
        }

        init(variant: MultiSigMemberVariant, payload: Data, member: SuiMultiSigPublicKey.PublicKey) throws(PasskeyError) {
            switch (variant, member) {
            case (.passkey, .passkey):
                self = try .passkey(PasskeySignature(serializedRepresentation: payload))
            case let (.mldsa65, .mldsa65(key)):
                self = try .mldsa65(MLDSA65Signature(rawRepresentation: payload, publicKey: key))
            default:
                throw .malformedMultiSigSignature
            }
            guard publicKey == member else {
                throw .signerMismatch
            }
        }

        func encode(into encoder: inout BCSEncoder) {
            switch self {
            case .passkey(let signature):
                encoder.encode(uleb128: MultiSigMemberVariant.passkey.rawValue)
                encoder.encode(byteVector: signature.serializedRepresentation)
            case .mldsa65(let signature):
                encoder.encode(uleb128: MultiSigMemberVariant.mldsa65.rawValue)
                encoder.encode(rawBytes: signature.rawRepresentation)
            }
        }
    }

    /// The committee, as carried inside the signature. Untrusted until its address is checked against the expected signer.
    public let publicKey: SuiMultiSigPublicKey
    /// The member signatures, in committee order.
    public let signatures: [Signature]

    private static let maximumBitmap = UInt16(1 << SuiMultiSigPublicKey.maximumMemberCount) - 1

    private let memberIndices: [Int]

    /// Combines member signatures, given in any order, into a signature of `publicKey`.
    ///
    /// Each signature must come from a different member, and together their weights must reach the threshold.
    /// The member signatures themselves are not verified here; use `verify(_:signer:)`.
    ///
    /// - Throws: ``PasskeyError/signerMismatch`` for a signature from a key outside the committee,
    ///   ``PasskeyError/malformedMultiSigSignature`` for two signatures from one member,
    ///   or ``PasskeyError/insufficientSignatureWeight`` when the weights fall short of the threshold.
    public init(combining signatures: [Signature], publicKey: SuiMultiSigPublicKey) throws(PasskeyError) {
        var indexedSignatures: [(index: Int, signature: Signature)] = []
        for signature in signatures {
            guard let index = publicKey.index(of: signature.publicKey) else {
                throw .signerMismatch
            }
            guard !indexedSignatures.contains(where: { $0.index == index }) else {
                throw .malformedMultiSigSignature
            }
            indexedSignatures.append((index, signature))
        }
        indexedSignatures.sort { $0.index < $1.index }
        self.init(
            publicKey: publicKey,
            signatures: indexedSignatures.map(\.signature),
            memberIndices: indexedSignatures.map(\.index)
        )
        guard signedWeight >= Int(publicKey.threshold) else {
            throw .insufficientSignatureWeight
        }
    }

    /// Parses a serialized signature in the `flag || BCS(MultiSig)` format.
    ///
    /// The structure is checked, not the signatures or their weight: use `verify(_:signer:)`.
    ///
    /// - Throws: ``PasskeyError/malformedMultiSigSignature`` when the bytes do not decode, the bitmap does not match
    ///   the signatures, or a signature does not match its member's scheme;
    ///   ``PasskeyError/signerMismatch`` for a passkey signature that carries a key other than its member's;
    ///   ``PasskeyError/unsupportedPublicKeyAlgorithm`` for a member scheme other than passkey and ML-DSA-65;
    ///   ``PasskeyError/invalidMultiSigPublicKey`` for a committee that Sui would refuse.
    public init(serializedRepresentation: Data) throws(PasskeyError) {
        var reader = MultiSigReader(data: serializedRepresentation)
        guard try reader.readByte() == SignatureScheme.multiSig.rawValue else {
            throw .malformedMultiSigSignature
        }
        let count = try reader.readCount(maximum: SuiMultiSigPublicKey.maximumMemberCount)
        var payloads: [(variant: MultiSigMemberVariant, payload: Data)] = []
        for _ in 0..<count {
            try payloads.append(Self.readPayload(from: &reader))
        }
        let bitmap = try reader.readUInt16()
        let publicKey = try SuiMultiSigPublicKey(reader: &reader)
        let memberIndices = Self.memberIndices(in: bitmap)
        guard
            reader.isAtEnd,
            bitmap <= Self.maximumBitmap,
            memberIndices.count == count,
            memberIndices.allSatisfy({ $0 < publicKey.members.count })
        else {
            throw .malformedMultiSigSignature
        }
        var signatures: [Signature] = []
        for (encoded, index) in zip(payloads, memberIndices) {
            let member = publicKey.members[index].publicKey
            try signatures.append(Signature(variant: encoded.variant, payload: encoded.payload, member: member))
        }
        self.init(publicKey: publicKey, signatures: signatures, memberIndices: memberIndices)
    }

    private init(publicKey: SuiMultiSigPublicKey, signatures: [Signature], memberIndices: [Int]) {
        self.publicKey = publicKey
        self.signatures = signatures
        self.memberIndices = memberIndices
    }

    /// The bytes submitted to Sui alongside a transaction.
    public var serializedRepresentation: Data {
        var encoder = BCSEncoder()
        encoder.encode(byte: SignatureScheme.multiSig.rawValue)
        encoder.encode(uleb128: signatures.count)
        for signature in signatures {
            signature.encode(into: &encoder)
        }
        encoder.encode(uint16: bitmap)
        publicKey.encode(into: &encoder)
        return encoder.data
    }

    /// The base64 form accepted by Sui RPC and GraphQL endpoints.
    public func base64EncodedString() -> String {
        serializedRepresentation.base64EncodedString()
    }

    private var bitmap: UInt16 {
        memberIndices.reduce(0) { bitmap, index in
            bitmap | (UInt16(1) << index)
        }
    }

    private var signedWeight: Int {
        memberIndices.reduce(0) { total, index in
            total + Int(publicKey.members[index].weight)
        }
    }

    private static func memberIndices(in bitmap: UInt16) -> [Int] {
        (0..<SuiMultiSigPublicKey.maximumMemberCount).filter { index in
            bitmap & (UInt16(1) << index) != 0
        }
    }

    private static func readPayload(
        from reader: inout MultiSigReader
    ) throws(PasskeyError) -> (variant: MultiSigMemberVariant, payload: Data) {
        let variant = try reader.readVariant()
        switch variant {
        case .passkey:
            return try (variant, reader.readByteVector())
        case .mldsa65:
            return try (variant, reader.readBytes(count: MLDSA65Signature.rawLength))
        }
    }
}

#if compiler(>=6.2)
@available(iOS 26, macOS 26, visionOS 26, *)
extension SuiMultiSigSignature {
    /// Checks that the committee at `signer` produced this signature over `message`, as a Sui validator does:
    /// the committee must derive `signer`, every member signature must verify over the intent digest with its member's
    /// key, and the signing members' weights must reach the threshold.
    public func verify(_ message: IntentMessage, signer: SuiAddress) throws(PasskeyError) {
        guard publicKey.suiAddress == signer else {
            throw .signerMismatch
        }
        let digest = message.digest
        for signature in signatures {
            try signature.validate(digest: digest)
        }
        guard signedWeight >= Int(publicKey.threshold) else {
            throw .insufficientSignatureWeight
        }
    }

    /// Returns whether the committee at `signer` produced this signature over `message`. See ``verify(_:signer:)``.
    public func isValid(for message: IntentMessage, signer: SuiAddress) -> Bool {
        (try? verify(message, signer: signer)) != nil
    }
}

@available(iOS 26, macOS 26, visionOS 26, *)
extension SuiMultiSigSignature.Signature {
    func validate(digest: Data) throws(PasskeyError) {
        switch self {
        case .passkey(let signature):
            try signature.validate(challenge: digest)
        case .mldsa65(let signature):
            try signature.validate(digest: digest)
        }
    }
}
#endif
