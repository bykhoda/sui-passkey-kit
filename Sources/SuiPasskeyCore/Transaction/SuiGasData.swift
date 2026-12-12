/// Who pays for a transaction, with which coins, and up to what amount.
public struct SuiGasData: Hashable, Sendable {
    /// The most coins a transaction can pay gas with.
    public static let maximumPaymentCount = 256
    /// The highest gas price, in MIST per gas unit, that validators accept.
    public static let maximumPrice: UInt64 = 100_000
    /// The largest gas budget, in MIST, that a transaction can set.
    public static let maximumBudget: UInt64 = 50_000_000_000

    public let payment: [SuiObjectReference]
    public let owner: SuiAddress
    /// The gas price in MIST per gas unit, at least the reference gas price of the epoch.
    public let price: UInt64
    /// The most MIST the transaction may spend on gas.
    public let budget: UInt64

    public init(payment: [SuiObjectReference], owner: SuiAddress, price: UInt64, budget: UInt64) {
        self.payment = payment
        self.owner = owner
        self.price = price
        self.budget = budget
    }
}
