internal import SuiFoundation
import Foundation

/// A Sui multisig committee: member keys, the weight each member's signature adds, and the weight a transaction needs.
///
/// The address and the serialization follow the upgraded multisig format, the only one in which Sui accepts
/// ML-DSA-65 members.
public struct SuiMultiSigPublicKey: Hashable, Sendable {
    /// A key that signs as a committee member.
    public enum PublicKey: Hashable, Sendable {
        /// A passkey's P-256 key.
        case passkey(PasskeyPublicKey)
        /// An ML-DSA-65 key.
        case mldsa65(MLDSA65PublicKey)

        var variant: MultiSigMemberVariant {
            switch self {
            case .passkey:
                .passkey
            case .mldsa65:
                .mldsa65
            }
        }

        var scheme: SignatureScheme {
            switch self {
            case .passkey:
                .passkey
            case .mldsa65:
                .mldsa65
            }
        }

        var rawRepresentation: Data {
            switch self {
            case .passkey(let key):
                key.compressedRepresentation
            case .mldsa65(let key):
                key.rawRepresentation
            }
        }

        init(reader: inout MultiSigReader) throws(PasskeyError) {
            switch try reader.readVariant() {
            case .passkey:
                let bytes = try reader.readBytes(count: PasskeyPublicKey.compressedLength)
                self = try .passkey(PasskeyPublicKey(compressedRepresentation: bytes))
            case .mldsa65:
                let bytes = try reader.readBytes(count: MLDSA65PublicKey.rawLength)
                self = try .mldsa65(MLDSA65PublicKey(rawRepresentation: bytes))
            }
        }
    }

    /// A member key and the weight its signature adds.
    public struct Member: Hashable, Sendable {
        /// The key that signs for the member.
        public let publicKey: PublicKey
        /// The weight the member's signature adds toward the threshold.
        public let weight: UInt8

        /// Creates a member whose signature adds `weight` toward the threshold.
        public init(publicKey: PublicKey, weight: UInt8) {
            self.publicKey = publicKey
            self.weight = weight
        }
    }

    /// The most members a committee can have.
    public static let maximumMemberCount = 10

    /// The members, in the order that the address and the signature bitmap follow.
    public let members: [Member]
    /// The total weight of member signatures that authorizes a transaction.
    public let threshold: UInt16

    /// Creates a committee.
    ///
    /// The order of `members` is part of the committee: the same keys in another order have another address.
    ///
    /// - Throws: ``PasskeyError/invalidMultiSigPublicKey`` when there are no members or more than
    ///   ``maximumMemberCount``, a weight or the threshold is zero, a key repeats, or the weights add up to less
    ///   than the threshold.
    public init(members: [Member], threshold: UInt16) throws(PasskeyError) {
        guard
            (1...Self.maximumMemberCount).contains(members.count),
            threshold > 0,
            members.allSatisfy({ $0.weight > 0 }),
            Set(members.map(\.publicKey)).count == members.count,
            Self.totalWeight(of: members) >= Int(threshold)
        else {
            throw .invalidMultiSigPublicKey
        }
        self.members = members
        self.threshold = threshold
    }

    init(reader: inout MultiSigReader) throws(PasskeyError) {
        let count = try reader.readCount(maximum: Self.maximumMemberCount)
        var members: [Member] = []
        for _ in 0..<count {
            let publicKey = try PublicKey(reader: &reader)
            let weight = try reader.readByte()
            members.append(Member(publicKey: publicKey, weight: weight))
        }
        try self.init(members: members, threshold: reader.readUInt16())
    }

    /// The Sui address of the committee: BLAKE2b-256 over the multisig flag, the threshold,
    /// and each member's flagged key followed by its weight.
    public var suiAddress: SuiAddress {
        var encoder = BCSEncoder()
        encoder.encode(uint16: threshold)
        for member in members {
            encoder.encode(byte: member.publicKey.scheme.rawValue)
            encoder.encode(rawBytes: member.publicKey.rawRepresentation)
            encoder.encode(byte: member.weight)
        }
        return SuiAddress(scheme: .multiSig, publicKey: encoder.data)
    }

    /// Checks that signatures from `signers` would authorize a transaction: each key is a different member,
    /// and their weights reach the threshold.
    ///
    /// - Throws: ``PasskeyError/signerMismatch`` for a key outside the committee,
    ///   ``PasskeyError/malformedMultiSigSignature`` for a key given twice,
    ///   or ``PasskeyError/insufficientSignatureWeight`` when the weights fall short of the threshold.
    public func validate(signers: [PublicKey]) throws(PasskeyError) {
        guard try weight(of: memberIndices(of: signers)) >= Int(threshold) else {
            throw .insufficientSignatureWeight
        }
    }

    func memberIndices(of keys: [PublicKey]) throws(PasskeyError) -> [Int] {
        var indices: [Int] = []
        for key in keys {
            guard let index = members.firstIndex(where: { $0.publicKey == key }) else {
                throw .signerMismatch
            }
            guard !indices.contains(index) else {
                throw .malformedMultiSigSignature
            }
            indices.append(index)
        }
        return indices
    }

    func weight(of memberIndices: [Int]) -> Int {
        memberIndices.reduce(0) { total, index in
            total + Int(members[index].weight)
        }
    }

    func encode(into encoder: inout BCSEncoder) {
        encoder.encode(uleb128: members.count)
        for member in members {
            encoder.encode(uleb128: member.publicKey.variant.rawValue)
            encoder.encode(rawBytes: member.publicKey.rawRepresentation)
            encoder.encode(byte: member.weight)
        }
        encoder.encode(uint16: threshold)
    }

    private static func totalWeight(of members: [Member]) -> Int {
        members.reduce(0) { total, member in
            total + Int(member.weight)
        }
    }
}
