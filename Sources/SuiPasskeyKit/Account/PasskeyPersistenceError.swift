/// A passkey account was verified, but could not be saved.
///
/// Save ``account`` again once the underlying problem, such as a locked device, is resolved:
/// a passkey's public key is not returned again after registration.
public struct PasskeyPersistenceError: Error {
    /// The verified account.
    public let account: PasskeyAccount
    /// The error raised by the account store.
    public let underlyingError: any Error
}
