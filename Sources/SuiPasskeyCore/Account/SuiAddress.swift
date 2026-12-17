internal import SuiFoundation
import Foundation

/// A 32-byte Sui account address.
public struct SuiAddress: Hashable, Sendable, CustomStringConvertible {
    /// The length of an address in bytes.
    public static let length = 32

    static let suiFramework = SuiAddress(systemAddress: 0x2)

    /// The address bytes: BLAKE2b-256 of the signature scheme flag followed by the public key.
    public let rawValue: Data

    /// Creates an address from its 32 bytes, or returns `nil` for any other length.
    public init?(rawValue: Data) {
        guard rawValue.count == Self.length else {
            return nil
        }
        self.rawValue = Data(rawValue)
    }

    /// Parses the canonical form: `0x` followed by 64 hexadecimal digits in either case.
    public init?(_ description: String) {
        guard
            description.hasPrefix("0x"),
            description.count == 2 + 2 * Self.length,
            let rawValue = Data(hexString: description)
        else {
            return nil
        }
        self.init(rawValue: rawValue)
    }

    init(scheme: SignatureScheme, publicKey: Data) {
        self.init(hashing: Data([scheme.rawValue]) + publicKey)
    }

    init(hashing preimage: Data) {
        rawValue = Blake2b.hash(preimage, outputLength: Self.length)
    }

    init(systemAddress: UInt8) {
        rawValue = Data(count: Self.length - 1) + [systemAddress]
    }

    /// The canonical `0x`-prefixed hexadecimal form.
    public var description: String {
        "0x" + rawValue.hexString
    }
}
