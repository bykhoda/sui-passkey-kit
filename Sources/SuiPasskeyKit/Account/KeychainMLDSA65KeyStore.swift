#if compiler(>=6.2)
import Foundation

/// Stores ML-DSA-65 signing keys in the Keychain, one item per key, named by the key's Sui address.
///
/// Items never sync, never leave the device and cannot be read while it is locked. A Secure Enclave key works only
/// on the device that generated it, and a software key stored here is no backup.
@available(iOS 26, macOS 26, visionOS 26, *)
public actor KeychainMLDSA65KeyStore {
    /// The Keychain service used when none is given.
    public static let defaultService = "io.github.bykhoda.SuiPasskeyKit.MLDSA65"

    private let service: String
    private let keychain: any KeychainClient
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    /// - Parameters:
    ///   - service: The Keychain service that groups the keys.
    ///   - accessGroup: A Keychain access group to share keys with app extensions, or `nil` for the app's default group.
    public init(service: String = KeychainMLDSA65KeyStore.defaultService, accessGroup: String? = nil) {
        self.init(service: service, accessGroup: accessGroup, services: SystemKeychainServices())
    }

    init(service: String, accessGroup: String?, services: any KeychainServices) {
        let keychain = SystemKeychainClient(
            accessGroup: accessGroup,
            isSynchronizable: false,
            requiresUnlockedDevice: true,
            services: services
        )
        self.init(service: service, keychain: keychain)
    }

    init(service: String, keychain: any KeychainClient) {
        self.service = service
        self.keychain = keychain
    }

    /// Saves the key of `signer`, replacing a key stored for the same address.
    public func save(_ signer: SecureEnclaveMLDSA65Signer) throws {
        try write(StoredMLDSA65Key(signer), address: signer.address)
    }

    /// Saves the seed of `signer`, replacing a key stored for the same address.
    ///
    /// Store a software key only where the device has no Secure Enclave, such as the Simulator.
    public func save(_ signer: SoftwareMLDSA65Signer) throws {
        try write(StoredMLDSA65Key(signer), address: signer.address)
    }

    /// Returns the signer stored for `address`, or `nil` when there is none.
    ///
    /// - Throws: ``MLDSA65KeyStoreError/corruptedKey(address:)`` for a record that cannot be read, a ``KeychainError``,
    ///   or the error the Secure Enclave raises while restoring its key, which may be temporary.
    public func signer(for address: SuiAddress) throws -> (any MLDSA65Signing)? {
        guard let data = try keychain.item(service: service, account: address.description) else {
            return nil
        }
        let record: StoredMLDSA65Key
        do {
            record = try decoder.decode(StoredMLDSA65Key.self, from: data)
        } catch {
            throw MLDSA65KeyStoreError.corruptedKey(address: address)
        }
        return try record.signer(address: address)
    }

    /// Removes the key stored for `address`, including one that can no longer be restored.
    public func removeKey(for address: SuiAddress) throws {
        try keychain.delete(service: service, account: address.description)
    }

    private func write(_ record: StoredMLDSA65Key, address: SuiAddress) throws {
        try keychain.write(encoder.encode(record), service: service, account: address.description)
    }
}
#endif
