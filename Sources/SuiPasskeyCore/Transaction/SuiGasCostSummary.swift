/// The gas a transaction used, in MIST.
public struct SuiGasCostSummary: Hashable, Sendable {
    private static let safeOverheadGasUnits: UInt64 = 1000

    public let computationCost: UInt64
    public let storageCost: UInt64
    public let storageRebate: UInt64

    public init(computationCost: UInt64, storageCost: UInt64, storageRebate: UInt64) {
        self.computationCost = computationCost
        self.storageCost = storageCost
        self.storageRebate = storageRebate
    }

    /// Returns the budget for a transaction that used this gas in a simulation, as the TypeScript SDK computes it:
    /// the computation cost plus a safety margin of 1000 gas units, plus the net storage cost when positive.
    public func gasBudget(gasPrice: UInt64) -> UInt64 {
        let overhead = Self.saturatingProduct(Self.safeOverheadGasUnits, gasPrice)
        let computationWithOverhead = Self.saturatingSum(computationCost, overhead)
        let storageWithOverhead = Self.saturatingSum(computationWithOverhead, storageCost)
        guard storageWithOverhead > storageRebate else {
            return computationWithOverhead
        }
        return max(storageWithOverhead - storageRebate, computationWithOverhead)
    }

    private static func saturatingSum(_ lhs: UInt64, _ rhs: UInt64) -> UInt64 {
        let (sum, overflow) = lhs.addingReportingOverflow(rhs)
        return overflow ? .max : sum
    }

    private static func saturatingProduct(_ lhs: UInt64, _ rhs: UInt64) -> UInt64 {
        let (product, overflow) = lhs.multipliedReportingOverflow(by: rhs)
        return overflow ? .max : product
    }
}
