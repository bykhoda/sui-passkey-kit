import Foundation
import Security

/// A Keychain Services failure.
public enum KeychainError: Error, Equatable, Sendable {
    /// A Keychain Services call returned an unexpected status, such as `errSecInteractionNotAllowed` before first unlock.
    case unexpectedStatus(OSStatus)
    /// The Keychain returned an item without the expected attributes or data.
    case unexpectedItemData
}

extension KeychainError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .unexpectedStatus(let status):
            SecCopyErrorMessageString(status, nil) as String? ?? "Keychain error \(status)"
        case .unexpectedItemData:
            "The Keychain returned an item in an unexpected format."
        }
    }
}
