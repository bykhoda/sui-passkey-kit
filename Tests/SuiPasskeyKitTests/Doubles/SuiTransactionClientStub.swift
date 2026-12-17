import Foundation
@testable import SuiPasskeyKit

actor SuiTransactionClientStub: SuiTransactionClient {
    enum Execution: Sendable {
        case matchingDigest(SuiTransactionEffects.Status)
        case effects(SuiTransactionEffects)
    }

    static let gasUsed = SuiGasCostSummary(computationCost: 1_000_000, storageCost: 1_976_000, storageRebate: 978_120)

    private(set) var simulatedTransactions: [SuiTransactionData] = []
    private(set) var executions: [(transaction: SuiTransactionData, signatures: [Data])] = []
    private(set) var aliasReadCount = 0
    private(set) var coinOwners: [SuiAddress] = []

    private let gasPrice: UInt64
    private let coins: [SuiCoin]
    private let gasUsed: SuiGasCostSummary
    private let simulationStatus: SuiTransactionEffects.Status
    private let execution: Execution
    private let aliasStateVersion: UInt64
    private var aliasReads: [SuiAddressAliases]

    init(
        gasPrice: UInt64 = 1000,
        coins: [SuiCoin],
        gasUsed: SuiGasCostSummary = SuiTransactionClientStub.gasUsed,
        simulationStatus: SuiTransactionEffects.Status = .success,
        execution: Execution = .matchingDigest(.success),
        aliasReads: [SuiAddressAliases] = [],
        aliasStateVersion: UInt64 = 1
    ) {
        self.gasPrice = gasPrice
        self.coins = coins
        self.gasUsed = gasUsed
        self.simulationStatus = simulationStatus
        self.execution = execution
        self.aliasReads = aliasReads
        self.aliasStateVersion = aliasStateVersion
    }

    func referenceGasPrice() -> UInt64 {
        gasPrice
    }

    func suiCoins(owner: SuiAddress) -> [SuiCoin] {
        coinOwners.append(owner)
        return coins
    }

    func simulate(_ transaction: SuiTransactionData) -> SuiTransactionEffects {
        simulatedTransactions.append(transaction)
        return SuiTransactionEffects(digest: transaction.digest, status: simulationStatus, gasUsed: gasUsed)
    }

    func execute(_ transaction: SuiTransactionData, signatures: [Data]) -> SuiTransactionEffects {
        executions.append((transaction, signatures))
        switch execution {
        case .matchingDigest(let status):
            return SuiTransactionEffects(digest: transaction.digest, status: status, gasUsed: Self.gasUsed)
        case .effects(let effects):
            return effects
        }
    }

    func addressAliases(of address: SuiAddress) throws -> SuiAddressAliases {
        aliasReadCount += 1
        guard let aliases = aliasReads.first else {
            throw URLError(.resourceUnavailable)
        }
        if aliasReads.count > 1 {
            aliasReads.removeFirst()
        }
        return aliases
    }

    func addressAliasStateVersion() -> UInt64 {
        aliasStateVersion
    }
}
