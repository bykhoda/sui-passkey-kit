import Foundation
@testable import SuiPasskeyKit
import SuiPasskeyTestSupport
import Testing

@Suite("Passkey transaction sender")
struct PasskeyTransactionSenderTests {
    private static let recipient = SuiAddress.filled(with: 0xCD)
    private static let amount: UInt64 = 1_000_000_000

    @Test("Budgets gas from a simulation and executes the signed transfer")
    func transfersWithSimulatedBudget() async throws {
        let authenticator = try SoftwarePasskeyAuthenticatorFake()
        let account = Self.account(for: authenticator)
        let coins = [SuiCoin.filled(with: 0x01, balance: 3_000_000_000), SuiCoin.filled(with: 0x02, balance: 9_000_000_000)]
        let client = SuiTransactionClientStub(gasPrice: 750, coins: coins)
        let sender = PasskeyTransactionSender(signer: PasskeySigner(account: account, authenticator: authenticator), client: client)

        let effects = try await sender.transferSUI(amount: Self.amount, to: Self.recipient)

        let execution = try #require(await client.executions.first)
        let budget = SuiTransactionClientStub.gasUsed.gasBudget(gasPrice: 750)
        let gasData = SuiGasData(payment: [coins[1].reference, coins[0].reference], owner: account.address, price: 750, budget: budget)
        let expected = SuiTransactionData.transferSUI(amount: Self.amount, to: Self.recipient, sender: account.address, gasData: gasData)
        let signature = try PasskeySignature(serializedRepresentation: try #require(execution.signatures.first))
        let draft = try #require(await client.simulatedTransactions.first)
        #expect(execution.transaction == expected)
        #expect(effects.digest == expected.digest)
        #expect(signature.isValid(for: .transaction(expected.bcsRepresentation), signer: account.address))
        #expect(draft.bcsRepresentation.count < expected.bcsRepresentation.count)
        #expect(await client.simulatedTransactions.count == 1)
    }

    @Test("Does not ask the passkey to sign a transaction that fails in simulation", .tags(.security))
    func stopsOnFailedSimulation() async throws {
        let authenticator = try SoftwarePasskeyAuthenticatorFake()
        let client = SuiTransactionClientStub(coins: [SuiCoin.filled(with: 0x01, balance: .max)], simulationStatus: .failure("MoveAbort"))

        await #expect(throws: PasskeyTransactionError.simulationFailed("MoveAbort")) {
            try await sender(authenticator, client).transferSUI(amount: Self.amount, to: Self.recipient)
        }
        #expect(await authenticator.authenticationRequests.isEmpty)
        #expect(await client.executions.isEmpty)
    }

    @Test(
        "Refuses a transfer the coins cannot cover",
        arguments: [
            ([UInt64](), Self.amount),
            ([1_000_000_000, 500_000], Self.amount),
            ([.max, .max], UInt64.max),
        ]
    )
    func refusesInsufficientBalance(balances: [UInt64], amount: UInt64) async throws {
        let authenticator = try SoftwarePasskeyAuthenticatorFake()
        let coins = balances.enumerated().map { SuiCoin.filled(with: UInt8($0.offset + 1), balance: $0.element) }
        let client = SuiTransactionClientStub(coins: coins)

        await #expect(throws: PasskeyTransactionError.self) {
            try await sender(authenticator, client).transferSUI(amount: amount, to: Self.recipient)
        }
        #expect(await authenticator.authenticationRequests.isEmpty)
    }

    @Test("Reports the exact shortfall")
    func reportsShortfall() async throws {
        let client = SuiTransactionClientStub(coins: [SuiCoin.filled(with: 0x01, balance: 1_000_000)])
        let required = Self.amount + SuiTransactionClientStub.gasUsed.gasBudget(gasPrice: 1000)

        await #expect(throws: PasskeyTransactionError.insufficientBalance(required: required, available: 1_000_000)) {
            try await sender(try SoftwarePasskeyAuthenticatorFake(), client).transferSUI(amount: Self.amount, to: Self.recipient)
        }
    }

    @Test("Surfaces an execution that failed on chain with its digest and reason")
    func surfacesFailedExecution() async throws {
        let client = SuiTransactionClientStub(
            coins: [SuiCoin.filled(with: 0x01, balance: .max)],
            execution: .matchingDigest(.failure("InsufficientGas"))
        )

        let error = await #expect(throws: PasskeyTransactionError.self) {
            try await sender(try SoftwarePasskeyAuthenticatorFake(), client).transferSUI(amount: Self.amount, to: Self.recipient)
        }

        let digest = try #require(await client.executions.first?.transaction.digest)
        #expect(error == .executionFailed(digest: digest, message: "InsufficientGas"))
    }

    @Test("Refuses a gas price above the protocol maximum before signing", .tags(.security))
    func refusesExcessiveGasPrice() async throws {
        let authenticator = try SoftwarePasskeyAuthenticatorFake()
        let client = SuiTransactionClientStub(gasPrice: SuiGasData.maximumPrice + 1, coins: [SuiCoin.filled(with: 0x01, balance: .max)])

        await #expect(throws: PasskeyTransactionError.gasPriceTooHigh(SuiGasData.maximumPrice + 1)) {
            try await sender(authenticator, client).transferSUI(amount: Self.amount, to: Self.recipient)
        }
        #expect(await authenticator.authenticationRequests.isEmpty)
        #expect(await client.simulatedTransactions.isEmpty)
    }

    @Test("Caps the budget at the protocol maximum the simulation ran with", .tags(.security))
    func capsBudgetAtMaximum() async throws {
        let authenticator = try SoftwarePasskeyAuthenticatorFake()
        let address = Self.account(for: authenticator).address
        let coin = SuiCoin.filled(with: 0x01, balance: .max)
        let hostileGas = SuiGasCostSummary(computationCost: .max, storageCost: 0, storageRebate: 0)
        let client = SuiTransactionClientStub(coins: [coin], gasUsed: hostileGas)

        _ = try await sender(authenticator, client).transferSUI(amount: Self.amount, to: Self.recipient)

        let gasData = SuiGasData(payment: [coin.reference], owner: address, price: 1000, budget: SuiGasData.maximumBudget)
        let expected = SuiTransactionData.transferSUI(amount: Self.amount, to: Self.recipient, sender: address, gasData: gasData)
        #expect(await client.executions.first?.transaction == expected)
    }

    @Test("Rejects effects that belong to another transaction", .tags(.security))
    func rejectsForeignEffects() async throws {
        let foreign = SuiTransactionEffects(digest: "Other", status: .success, gasUsed: SuiTransactionClientStub.gasUsed)
        let client = SuiTransactionClientStub(coins: [SuiCoin.filled(with: 0x01, balance: .max)], execution: .effects(foreign))

        await #expect(throws: PasskeyTransactionError.unexpectedEffects(digest: "Other")) {
            try await sender(try SoftwarePasskeyAuthenticatorFake(), client).transferSUI(amount: Self.amount, to: Self.recipient)
        }
    }

    @Test("Simulates a prebuilt transaction before signing it as it is")
    func executesPrebuiltTransaction() async throws {
        let authenticator = try SoftwarePasskeyAuthenticatorFake()
        let client = SuiTransactionClientStub(coins: [])
        let transaction = SuiTransactionData(bcsRepresentation: Data([0x00, 0x01]))

        let effects = try await sender(authenticator, client).execute(transaction)

        let signature = try PasskeySignature(serializedRepresentation: try #require(await client.executions.first?.signatures.first))
        #expect(await client.simulatedTransactions == [transaction])
        #expect(effects.digest == transaction.digest)
        #expect(signature.isValid(for: .transaction(transaction.bcsRepresentation), signer: Self.account(for: authenticator).address))
    }

    @Test("Does not sign a prebuilt transaction that fails in simulation", .tags(.security))
    func stopsPrebuiltTransactionOnFailedSimulation() async throws {
        let authenticator = try SoftwarePasskeyAuthenticatorFake()
        let client = SuiTransactionClientStub(coins: [], simulationStatus: .failure(nil))

        await #expect(throws: PasskeyTransactionError.simulationFailed(nil)) {
            try await sender(authenticator, client).execute(SuiTransactionData(bcsRepresentation: Data([0x00])))
        }
        #expect(await authenticator.authenticationRequests.isEmpty)
        #expect(await client.executions.isEmpty)
    }

    @Test("Rejects foreign effects for a prebuilt transaction", .tags(.security))
    func rejectsForeignEffectsForPrebuiltTransaction() async throws {
        let foreign = SuiTransactionEffects(digest: "Other", status: .success, gasUsed: SuiTransactionClientStub.gasUsed)
        let client = SuiTransactionClientStub(coins: [], execution: .effects(foreign))

        await #expect(throws: PasskeyTransactionError.unexpectedEffects(digest: "Other")) {
            try await sender(try SoftwarePasskeyAuthenticatorFake(), client).execute(SuiTransactionData(bcsRepresentation: Data([0x00])))
        }
    }

    private func sender(_ authenticator: SoftwarePasskeyAuthenticatorFake, _ client: SuiTransactionClientStub) -> PasskeyTransactionSender {
        let signer = PasskeySigner(account: Self.account(for: authenticator), authenticator: authenticator)
        return PasskeyTransactionSender(signer: signer, client: client)
    }

    private static func account(for authenticator: SoftwarePasskeyAuthenticatorFake) -> PasskeyAccount {
        PasskeyAccount(
            credentialID: authenticator.credentialID,
            publicKey: authenticator.publicKey,
            relyingPartyID: authenticator.relyingPartyID,
            userName: "alice"
        )
    }
}
