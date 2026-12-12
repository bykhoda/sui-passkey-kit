internal import SuiFoundation
import Foundation

/// A 32-byte Sui account address.
public struct SuiAddress: Hashable, Sendable, CustomStringConvertible {
    /// The length of an address in bytes.
    public static let length = 32

    /// The address bytes: BLAKE2b-256 of the signature scheme flag followed by the public key.
    public let rawValue: Data

    init(publicKey: PasskeyPublicKey) {
        let flaggedKey = Data([SignatureScheme.passkey.rawValue]) + publicKey.compressedRepresentation
        rawValue = Blake2b.hash(flaggedKey, outputLength: Self.length)
    }

    /// The canonical `0x`-prefixed hexadecimal form.
    public var description: String {
        "0x" + rawValue.hexString
    }
}
