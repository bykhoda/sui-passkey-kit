internal import CryptoKit
import Foundation

/// A compressed secp256r1 public key that controls a Sui passkey account.
public struct PasskeyPublicKey: Hashable, Sendable {
    /// The length of a SEC 1 compressed point: a parity prefix and the 32-byte x-coordinate.
    public static let compressedLength = 33

    /// The key as a SEC 1 compressed point.
    public let compressedRepresentation: Data

    /// Creates a key from a SEC 1 compressed point.
    ///
    /// - Throws: ``PasskeyError/invalidPublicKey`` when the bytes are not a point on the P-256 curve.
    public init(compressedRepresentation: Data) throws(PasskeyError) {
        guard
            compressedRepresentation.count == Self.compressedLength,
            (try? P256.Signing.PublicKey(compressedRepresentation: compressedRepresentation)) != nil
        else {
            throw .invalidPublicKey
        }
        self.compressedRepresentation = Data(compressedRepresentation)
    }

    /// Recovers the key of a passkey from two of its assertions, each over a fresh challenge.
    ///
    /// Recovery does not verify the ceremonies: check both with ``PasskeyAssertionVerifier`` before trusting the key.
    ///
    /// - Throws: ``PasskeyError/credentialMismatch``, ``PasskeyError/invalidSignatureEncoding``,
    ///   or ``PasskeyError/publicKeyNotRecovered`` when the signatures do not share exactly one key.
    public init(recoveringFrom first: PasskeyAssertion, _ second: PasskeyAssertion) throws(PasskeyError) {
        guard first.credentialID == second.credentialID else {
            throw .credentialMismatch
        }
        let commonKeys = try Self.recoveryCandidates(from: first).intersection(Self.recoveryCandidates(from: second))
        guard commonKeys.count == 1, let key = commonKeys.first else {
            throw .publicKeyNotRecovered
        }
        self = key
    }

    /// Returns the up to four keys that can have signed `assertion`, for picking one by another means,
    /// such as the candidate whose Sui address already holds objects.
    public static func recoveryCandidates(from assertion: PasskeyAssertion) throws(PasskeyError) -> Set<PasskeyPublicKey> {
        try P256PublicKeyRecovery().candidates(for: assertion)
    }

    init(coseKey: COSEKey) throws(PasskeyError) {
        guard let key = try? P256.Signing.PublicKey(x963Representation: coseKey.x963Representation) else {
            throw .invalidPublicKey
        }
        compressedRepresentation = key.compressedRepresentation
    }

    /// The Sui address derived from the passkey signature scheme flag and this key.
    public var suiAddress: SuiAddress {
        SuiAddress(scheme: .passkey, publicKey: compressedRepresentation)
    }

    func isValidSignature(_ signature: P256LowSSignature, for message: Data) -> Bool {
        guard
            let key = try? P256.Signing.PublicKey(compressedRepresentation: compressedRepresentation),
            let ecdsaSignature = try? P256.Signing.ECDSASignature(rawRepresentation: signature.rawRepresentation)
        else {
            return false
        }
        return key.isValidSignature(ecdsaSignature, for: message)
    }
}

extension PasskeyPublicKey: Codable {
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        try self.init(compressedRepresentation: container.decode(Data.self))
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(compressedRepresentation)
    }
}
