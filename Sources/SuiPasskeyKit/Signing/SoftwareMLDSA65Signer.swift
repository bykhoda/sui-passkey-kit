#if compiler(>=6.2)
internal import CryptoKit
import Foundation

/// Signs with an ML-DSA-65 key held in memory.
///
/// Use it where no Secure Enclave is available, such as the Simulator, or for a backup key kept off the device.
/// The seed is the whole key: anyone who reads it can sign.
@available(iOS 26, macOS 26, visionOS 26, *)
public struct SoftwareMLDSA65Signer: MLDSA65Signing {
    public let publicKey: MLDSA65PublicKey

    /// The 32-byte seed the key derives from. Keep it as secret as the key itself.
    public var seedRepresentation: Data {
        privateKey.seedRepresentation
    }

    private let privateKey: MLDSA65.PrivateKey

    /// Generates a key.
    public init() throws {
        try self.init(privateKey: MLDSA65.PrivateKey())
    }

    /// Restores a key from its 32-byte seed.
    ///
    /// - Throws: A CryptoKit error when the seed is not 32 bytes long.
    public init(seedRepresentation: Data) throws {
        try self.init(privateKey: MLDSA65.PrivateKey(seedRepresentation: seedRepresentation, publicKey: nil))
    }

    private init(privateKey: MLDSA65.PrivateKey) throws {
        self.privateKey = privateKey
        publicKey = try MLDSA65PublicKey(rawRepresentation: privateKey.publicKey.rawRepresentation)
    }

    public func signature(for digest: Data) throws -> Data {
        try privateKey.signature(for: digest)
    }
}
#endif
