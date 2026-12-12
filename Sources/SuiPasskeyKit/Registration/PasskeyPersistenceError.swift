/// A passkey was created and verified, but its account could not be saved.
///
/// The public key of a passkey is only returned at registration, so the account must not be dropped:
/// save ``account`` again once the underlying problem, such as a locked device, is resolved.
public struct PasskeyPersistenceError: Error {
    /// The verified account of the new passkey.
    public let account: PasskeyAccount
    /// The error raised by the account store.
    public let underlyingError: any Error
}
