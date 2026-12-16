import Foundation

/// An ML-DSA-65 public key, as defined by FIPS 204, that signs for a Sui account or a multisig committee member.
public struct MLDSA65PublicKey: Hashable, Sendable {
    /// The length of an encoded ML-DSA-65 public key.
    public static let rawLength = 1952

    /// The key in its FIPS 204 encoding.
    public let rawRepresentation: Data

    /// Creates a key from its FIPS 204 encoding.
    ///
    /// Every string of ``rawLength`` bytes encodes an ML-DSA-65 key, so only the length is checked.
    ///
    /// - Throws: ``PasskeyError/invalidPublicKey`` when the bytes have another length.
    public init(rawRepresentation: Data) throws(PasskeyError) {
        guard rawRepresentation.count == Self.rawLength else {
            throw .invalidPublicKey
        }
        self.rawRepresentation = Data(rawRepresentation)
    }

    /// The Sui address derived from the ML-DSA-65 signature scheme flag and this key.
    public var suiAddress: SuiAddress {
        SuiAddress(scheme: .mldsa65, publicKey: rawRepresentation)
    }
}

// MARK: - Codable

extension MLDSA65PublicKey: Codable {
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        try self.init(rawRepresentation: container.decode(Data.self))
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawRepresentation)
    }
}
