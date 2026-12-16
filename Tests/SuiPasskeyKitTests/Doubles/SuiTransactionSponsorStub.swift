import Foundation
@testable import SuiPasskeyKit
import SuiPasskeyTestSupport

actor SuiTransactionSponsorStub: SuiTransactionSponsor {
    static let address = SuiAddress.filled(with: 0x5A)
    static let gasData = SuiGasData(
        payment: [SuiCoin.filled(with: 0x77, balance: 0).reference],
        owner: address,
        price: 1000,
        budget: 5_000_000
    )

    private(set) var requests: [(kind: SuiTransactionKind, sender: SuiAddress)] = []
    private(set) var executions: [(transaction: SuiTransactionData, senderSignature: Data)] = []

    private let transaction: @Sendable (SuiTransactionKind, SuiAddress) -> SuiTransactionData
    private let execution: SuiTransactionClientStub.Execution

    init(
        execution: SuiTransactionClientStub.Execution = .matchingDigest(.success),
        transaction: @escaping @Sendable (SuiTransactionKind, SuiAddress) -> SuiTransactionData = { kind, sender in
            SuiTransactionData(kind: kind, sender: sender, gasData: SuiTransactionSponsorStub.gasData)
        }
    ) {
        self.execution = execution
        self.transaction = transaction
    }

    func sponsor(_ kind: SuiTransactionKind, sender: SuiAddress) -> SuiTransactionData {
        requests.append((kind, sender))
        return transaction(kind, sender)
    }

    func execute(_ transaction: SuiTransactionData, senderSignature: Data) -> SuiTransactionEffects {
        executions.append((transaction, senderSignature))
        switch execution {
        case .matchingDigest(let status):
            return SuiTransactionEffects(digest: transaction.digest, status: status, gasUsed: SuiTransactionClientStub.gasUsed)
        case .effects(let effects):
            return effects
        }
    }
}
