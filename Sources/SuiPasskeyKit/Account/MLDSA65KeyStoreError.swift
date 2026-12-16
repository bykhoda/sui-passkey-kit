#if compiler(>=6.2)
import Foundation

/// Errors raised by ``KeychainMLDSA65KeyStore`` beyond Keychain Services failures.
public enum MLDSA65KeyStoreError: Error, Equatable, Sendable {
    /// The record stored for this address is damaged, holds a key of another address, or was written by a newer
    /// version of this package. Unless a newer version can read it, remove it with
    /// ``KeychainMLDSA65KeyStore/removeKey(for:)``.
    case corruptedKey(address: SuiAddress)
}
#endif
