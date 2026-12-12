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

    init(coseKey: COSEKey) throws(PasskeyError) {
        guard let key = try? P256.Signing.PublicKey(x963Representation: coseKey.x963Representation) else {
            throw .invalidPublicKey
        }
        compressedRepresentation = key.compressedRepresentation
    }

    /// The Sui address derived from the passkey signature scheme flag and this key.
    public var suiAddress: SuiAddress {
        SuiAddress(publicKey: self)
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
