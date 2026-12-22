#if compiler(>=6.2)
internal import CryptoKit
import Foundation
import Security

/// Signs with an ML-DSA-65 key that the Secure Enclave generates and never releases.
///
/// The key is bound to this device: it does not sync and does not survive erasing the device, so an account that
/// depends on it needs another way to sign, such as a backup member of its committee.
@available(iOS 26, macOS 26, visionOS 26, *)
public struct SecureEnclaveMLDSA65Signer: MLDSA65Signing {
    /// Whether this device has a Secure Enclave. The Simulator has none.
    public static var isAvailable: Bool {
        SecureEnclave.isAvailable
    }

    public let publicKey: MLDSA65PublicKey

    /// The key encrypted by this device's Secure Enclave. Only this Secure Enclave can use it; store it to sign later.
    public var dataRepresentation: Data {
        privateKey.dataRepresentation
    }

    private let privateKey: SecureEnclave.MLDSA65.PrivateKey

    /// Generates a key in the Secure Enclave.
    ///
    /// - Parameter accessControlFlags: What each signature requires. The default, `.userPresence`, asks for
    ///   Face ID, Touch ID or the device passcode; empty flags let the key sign without asking.
    ///   Face ID needs `NSFaceIDUsageDescription` in the app's Info.plist; without it `.userPresence` goes straight to the passcode.
    ///   `.privateKeyUsage` is always added, and the key is usable only while the device is unlocked.
    public init(accessControlFlags: SecAccessControlCreateFlags = .userPresence) throws {
        var error: Unmanaged<CFError>?
        guard
            let accessControl = SecAccessControlCreateWithFlags(
                nil,
                kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
                accessControlFlags.union(.privateKeyUsage),
                &error
            )
        else {
            throw error?.takeRetainedValue() ?? KeychainError.unexpectedStatus(errSecParam)
        }
        try self.init(privateKey: SecureEnclave.MLDSA65.PrivateKey(accessControl: accessControl))
    }

    /// Restores a key from ``dataRepresentation``.
    ///
    /// The data carries the public key unprotected, so altered data can restore a key that reports another
    /// ``publicKey`` and cannot sign. Compare ``publicKey`` with the key or address you saved before relying on it,
    /// as ``KeychainMLDSA65KeyStore`` does.
    ///
    /// - Throws: An error when the Secure Enclave cannot read the data.
    public init(dataRepresentation: Data) throws {
        try self.init(privateKey: SecureEnclave.MLDSA65.PrivateKey(dataRepresentation: dataRepresentation))
    }

    private init(privateKey: SecureEnclave.MLDSA65.PrivateKey) throws {
        self.privateKey = privateKey
        publicKey = try MLDSA65PublicKey(rawRepresentation: privateKey.publicKey.rawRepresentation)
    }

    public func signature(for digest: Data) throws -> Data {
        try privateKey.signature(for: digest)
    }
}
#endif
