import Foundation

/// Builds, signs and executes Sui transactions for a passkey account or a ``HybridAccount``.
public struct PasskeyTransactionSender: Sendable {
    private let signer: any SuiTransactionSigning
    private let client: any SuiTransactionClient

    /// Creates a sender for the account of a passkey.
    public init(signer: PasskeySigner, client: SuiGraphQLClient) {
        self.init(signer: signer, client: client as any SuiTransactionClient)
    }

    init(signer: any SuiTransactionSigning, client: any SuiTransactionClient) {
        self.signer = signer
        self.client = client
    }

    /// Sends `amount` MIST to `recipient`, paying gas from the account's SUI coins.
    ///
    /// The gas budget comes from a simulation, as in the TypeScript SDK, so the account signs only a transaction
    /// that the node expects to succeed. Gas is paid with up to `SuiGasData.maximumPaymentCount` coins,
    /// so an account that holds more may need to merge them first.
    public func transferSUI(amount: UInt64, to recipient: SuiAddress) async throws -> SuiTransactionEffects {
        let sender = signer.sender
        async let gasPrice = client.referenceGasPrice()
        async let coins = client.suiCoins(owner: sender)
        let price = try await gasPrice
        guard price <= SuiGasData.maximumPrice else {
            throw PasskeyTransactionError.gasPriceTooHigh(price)
        }
        let budget = try await simulatedBudget(amount: amount, to: recipient, sender: sender, price: price)

        let payment = try await coins.sorted { $0.balance > $1.balance }
        let available = Self.balance(of: payment)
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
    /// The account signs these bytes as they are and neither the passkey nor the Secure Enclave shows what they do,
    /// so pass only transactions your app built or checked.
    public func execute(_ transaction: SuiTransactionData) async throws -> SuiTransactionEffects {
        _ = try await simulate(transaction)
        return try await signAndExecute(transaction)
    }

    /// Sends `amount` MIST to `recipient` from the account's SUI coins, while `sponsor` pays for gas.
    ///
    /// Takes the fewest of the largest coins that cover `amount` and merges them into one before the split.
    public func transferSUI(
        amount: UInt64,
        to recipient: SuiAddress,
        sponsor: any SuiTransactionSponsor
    ) async throws -> SuiTransactionEffects {
        let coins = try await client.suiCoins(owner: signer.sender)
        let selected = Self.fewestCoins(covering: amount, from: coins)
        guard let primary = selected.first, Self.balance(of: selected) >= amount else {
            throw PasskeyTransactionError.insufficientBalance(required: amount, available: Self.balance(of: coins))
        }
        let kind = SuiTransactionKind.transferSUI(
            amount: amount,
            to: recipient,
            from: primary.reference,
            merging: selected.dropFirst().map(\.reference)
        )
        return try await execute(kind, sponsor: sponsor)
    }

    /// Asks `sponsor` to pay gas for `kind`, then signs and executes the result if it runs exactly `kind` for this account
    /// at the sponsor's expense and succeeds in simulation.
    ///
    /// The account signs these commands as they are and neither the passkey nor the Secure Enclave shows what they do,
    /// so pass only transaction kinds your app built or checked. The sponsor keeps the signed transaction and can execute it
    /// later, even after this call throws, until an object it uses changes.
    public func execute(_ kind: SuiTransactionKind, sponsor: any SuiTransactionSponsor) async throws -> SuiTransactionEffects {
        let sender = signer.sender
        let transaction = try await sponsor.sponsor(kind, sender: sender)
        guard let gasData = transaction.gasData(ifRunning: kind, for: sender), gasData.owner != sender else {
            throw PasskeyTransactionError.sponsorshipMismatch
        }
        _ = try await simulate(transaction)
        try Task.checkCancellation()
        let signature = try await signer.serializedSignature(forTransaction: transaction.bcsRepresentation)
        let effects = try await sponsor.execute(transaction, senderSignature: signature)
        return try checked(effects, of: transaction)
    }

    private static func fewestCoins(covering amount: UInt64, from coins: [SuiCoin]) -> [SuiCoin] {
        var selected: [SuiCoin] = []
        for coin in coins.sorted(by: { $0.balance > $1.balance }) {
            selected.append(coin)
            if balance(of: selected) >= amount {
                break
            }
        }
        return selected
    }

    private static func balance(of coins: [SuiCoin]) -> UInt64 {
        coins.reduce(UInt64(0)) { total, coin in
            let (sum, overflow) = total.addingReportingOverflow(coin.balance)
            return overflow ? .max : sum
        }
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
        let signature = try await signer.serializedSignature(forTransaction: transaction.bcsRepresentation)
        let effects = try await client.execute(transaction, signatures: [signature])
        return try checked(effects, of: transaction)
    }

    private func checked(_ effects: SuiTransactionEffects, of transaction: SuiTransactionData) throws -> SuiTransactionEffects {
        guard effects.digest == transaction.digest else {
            throw PasskeyTransactionError.unexpectedEffects(digest: effects.digest)
        }
        if case .failure(let message) = effects.status {
            throw PasskeyTransactionError.executionFailed(digest: effects.digest, message: message)
        }
        return effects
    }
}

#if compiler(>=6.2)
@available(iOS 26, macOS 26, visionOS 26, *)
extension PasskeyTransactionSender {
    /// Creates a sender for a ``HybridAccount``, whose members sign every transaction.
    public init(signer: HybridSigner, client: SuiGraphQLClient) {
        self.init(signer: signer, client: client as any SuiTransactionClient)
    }
}
#endif
