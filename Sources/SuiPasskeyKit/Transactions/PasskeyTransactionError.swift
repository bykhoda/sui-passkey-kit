/// Errors raised by ``PasskeyTransactionSender``.
public enum PasskeyTransactionError: Error, Equatable, Sendable {
    /// The node reported a gas price above the protocol maximum, so the passkey was not asked to sign.
    case gasPriceTooHigh(UInt64)
    /// The transaction failed in simulation, so the passkey was not asked to sign it.
    case simulationFailed(String?)
    /// The account's SUI coins cannot cover the amount and the gas budget, in MIST.
    case insufficientBalance(required: UInt64, available: UInt64)
    /// The network executed the transaction, which failed and still charged gas.
    case executionFailed(digest: String, message: String?)
    /// The node answered with the effects of another transaction.
    case unexpectedEffects(digest: String)
}
