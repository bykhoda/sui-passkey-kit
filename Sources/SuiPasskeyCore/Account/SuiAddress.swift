internal import SuiFoundation
import Foundation

/// A 32-byte Sui account address.
public struct SuiAddress: Hashable, Sendable, CustomStringConvertible {
    public static let length = 32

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
