/// A SUI coin owned by an account.
public struct SuiCoin: Hashable, Sendable {
    public let reference: SuiObjectReference
    /// The balance in MIST.
    public let balance: UInt64

    public init(reference: SuiObjectReference, balance: UInt64) {
        self.reference = reference
        self.balance = balance
    }
}
