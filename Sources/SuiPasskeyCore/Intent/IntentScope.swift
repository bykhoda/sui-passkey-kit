/// The domain a signed Sui message belongs to.
public enum IntentScope: UInt8, Sendable {
    case transactionData = 0
    case personalMessage = 3
}
