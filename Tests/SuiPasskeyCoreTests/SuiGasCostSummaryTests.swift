@testable import SuiPasskeyCore
import Testing

@Suite("Sui gas cost summary")
struct SuiGasCostSummaryTests {
    @Test("Adds a margin of 1000 gas units and the net storage cost")
    func addsMarginAndStorage() {
        let summary = SuiGasCostSummary(computationCost: 1_000_000, storageCost: 2_964_000, storageRebate: 978_120)

        #expect(summary.gasBudget(gasPrice: 1000) == 1_000_000 + 1_000_000 + 2_964_000 - 978_120)
    }

    @Test("Never budgets less than the computation cost and its margin")
    func coversComputationWhenRebateExceedsStorage() {
        let summary = SuiGasCostSummary(computationCost: 1_000_000, storageCost: 100, storageRebate: 5_000_000)

        #expect(summary.gasBudget(gasPrice: 750) == 1_000_000 + 750_000)
    }

    @Test("Saturates instead of overflowing on hostile values", .tags(.security))
    func saturatesOnOverflow() {
        let summary = SuiGasCostSummary(computationCost: .max, storageCost: .max, storageRebate: 0)

        #expect(summary.gasBudget(gasPrice: .max) == .max)
    }
}
