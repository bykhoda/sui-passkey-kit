import Security

/// A Keychain Services call that returned an unexpected status.
public enum KeychainError: Error, Equatable, Sendable {
    case unexpectedStatus(OSStatus)
}
