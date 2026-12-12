import Foundation

/// Builds, signs with a passkey and executes Sui transactions.
public struct PasskeyTransactionSender: Sendable {
    private let signer: PasskeySigner
    private let client: any SuiTransactionClient

    public init(signer: PasskeySigner, client: SuiGraphQLClient) {
        self.init(signer: signer, client: client as any SuiTransactionClient)
    }

    init(signer: PasskeySigner, client: any SuiTransactionClient) {
        self.signer = signer
        self.client = client
    }

    /// Sends `amount` MIST to `recipient`, paying gas from the account's SUI coins.
    ///
    /// The gas budget comes from a simulation, as in the TypeScript SDK, so the passkey signs only a transaction
    /// that the node expects to succeed. Gas is paid with up to `SuiGasData.maximumPaymentCount` coins,
    /// so an account that holds more may need to merge them first.
    public func transferSUI(amount: UInt64, to recipient: SuiAddress) async throws -> SuiTransactionEffects {
        let sender = signer.account.address
        async let gasPrice = client.referenceGasPrice()
        async let coins = client.suiCoins(owner: sender)
        let price = try await gasPrice
        guard price <= SuiGasData.maximumPrice else {
            throw PasskeyTransactionError.gasPriceTooHigh(price)
        }
        let budget = try await simulatedBudget(amount: amount, to: recipient, sender: sender, price: price)

        let payment = try await coins.sorted { $0.balance > $1.balance }
        let available = payment.reduce(UInt64(0)) { total, coin in
            let (sum, overflow) = total.addingReportingOverflow(coin.balance)
            return overflow ? .max : sum
        }
        let (required, overflow) = amount.addingReportingOverflow(budget)
        guard !overflow, required <= available else {
            throw PasskeyTransactionError.insufficientBalance(required: overflow ? .max : required, available: available)
        }
        let gasData = SuiGasData(payment: payment.map(\.reference), owner: sender, price: price, budget: budget)
        let transaction = SuiTransactionData.transferSUI(amount: amount, to: recipient, sender: sender, gasData: gasData)
        return try await signAndExecute(transaction)
    }

    /// Simulates a transaction built elsewhere, then signs and executes it if the simulation succeeds.
    ///
    /// The passkey signs these bytes as they are and the authenticator does not show what they do,
    /// so pass only transactions your app built or checked.
    public func execute(_ transaction: SuiTransactionData) async throws -> SuiTransactionEffects {
        _ = try await simulate(transaction)
        return try await signAndExecute(transaction)
    }

    private func simulatedBudget(amount: UInt64, to recipient: SuiAddress, sender: SuiAddress, price: UInt64) async throws -> UInt64 {
        let gasData = SuiGasData(payment: [], owner: sender, price: price, budget: SuiGasData.maximumBudget)
        let draft = SuiTransactionData.transferSUI(amount: amount, to: recipient, sender: sender, gasData: gasData)
        let budget = try await simulate(draft).gasUsed.gasBudget(gasPrice: price)
        return min(budget, SuiGasData.maximumBudget)
    }

    private func simulate(_ transaction: SuiTransactionData) async throws -> SuiTransactionEffects {
        let effects = try await client.simulate(transaction)
        if case .failure(let message) = effects.status {
            throw PasskeyTransactionError.simulationFailed(message)
        }
        return effects
    }

    private func signAndExecute(_ transaction: SuiTransactionData) async throws -> SuiTransactionEffects {
        try Task.checkCancellation()
        let signature = try await signer.signTransaction(transaction.bcsRepresentation)
        let effects = try await client.execute(transaction, signatures: [signature.serializedRepresentation])
        guard effects.digest == transaction.digest else {
            throw PasskeyTransactionError.unexpectedEffects(digest: effects.digest)
        }
        if case .failure(let message) = effects.status {
            throw PasskeyTransactionError.executionFailed(digest: effects.digest, message: message)
        }
        return effects
    }
}
