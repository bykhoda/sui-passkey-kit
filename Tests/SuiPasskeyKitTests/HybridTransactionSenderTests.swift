#if compiler(>=6.2)
import Foundation
@testable import SuiPasskeyKit
import SuiPasskeyTestSupport
import Testing

@Suite("Hybrid account transactions")
struct HybridTransactionSenderTests {
    private static let recipient = SuiAddress.filled(with: 0xCD)
    private static let amount: UInt64 = 1_000_000_000

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Sends SUI from the hybrid address with gas it pays")
    func transfersWithOwnGas() async throws {
        let fixture = try HybridAccountFixture()
        let coins = [SuiCoin.filled(with: 0x01, balance: 9_000_000_000)]
        let client = SuiTransactionClientStub(gasPrice: 750, coins: coins)

        let effects = try await Self.sender(fixture, client).transferSUI(amount: Self.amount, to: Self.recipient)

        let execution = try #require(await client.executions.first)
        let address = fixture.account.address
        let budget = SuiTransactionClientStub.gasUsed.gasBudget(gasPrice: 750)
        let gasData = SuiGasData(payment: [coins[0].reference], owner: address, price: 750, budget: budget)
        let expected = SuiTransactionData.transferSUI(amount: Self.amount, to: Self.recipient, sender: address, gasData: gasData)
        let signature = try SuiMultiSigSignature(serializedRepresentation: try #require(execution.signatures.first))
        #expect(execution.transaction == expected)
        #expect(execution.signatures.count == 1)
        #expect(effects.digest == expected.digest)
        #expect(signature.isValid(for: .transaction(expected.bcsRepresentation), signer: address))
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Signs a prebuilt transaction for the hybrid address after simulating it")
    func executesPrebuiltTransaction() async throws {
        let fixture = try HybridAccountFixture()
        let client = SuiTransactionClientStub(coins: [])
        let gasData = SuiGasData(payment: [], owner: fixture.account.address, price: 1000, budget: 2_000_000)
        let transaction = SuiTransactionData.transferAllSUI(to: Self.recipient, sender: fixture.account.address, gasData: gasData)

        _ = try await Self.sender(fixture, client).execute(transaction)

        let execution = try #require(await client.executions.first)
        let signature = try SuiMultiSigSignature(serializedRepresentation: try #require(execution.signatures.first))
        #expect(await client.simulatedTransactions == [transaction])
        #expect(signature.isValid(for: .transaction(transaction.bcsRepresentation), signer: fixture.account.address))
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Hands the sponsor a hybrid signature for the transaction it pays gas for")
    func transfersWithSponsor() async throws {
        let fixture = try HybridAccountFixture()
        let client = SuiTransactionClientStub(coins: [SuiCoin.filled(with: 0x01, balance: 3_000_000_000)])
        let sponsor = SuiTransactionSponsorStub()

        _ = try await Self.sender(fixture, client).transferSUI(amount: Self.amount, to: Self.recipient, sponsor: sponsor)

        let request = try #require(await sponsor.requests.first)
        let execution = try #require(await sponsor.executions.first)
        let signature = try SuiMultiSigSignature(serializedRepresentation: execution.senderSignature)
        #expect(request.sender == fixture.account.address)
        let gasData = execution.transaction.gasData(ifRunning: request.kind, for: fixture.account.address)
        #expect(gasData?.owner == SuiTransactionSponsorStub.address)
        #expect(signature.isValid(for: .transaction(execution.transaction.bcsRepresentation), signer: fixture.account.address))
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Sends SUI from an account whose alias set holds the hybrid account")
    func transfersFromAliasedAccount() async throws {
        let fixture = try HybridAccountFixture()
        let account = SuiAddress.filled(with: 0xA1)
        let coins = [SuiCoin.filled(with: 0x01, balance: 9_000_000_000)]
        let client = SuiTransactionClientStub(coins: coins)
        let signer = try HybridSigner(account: fixture.account, members: fixture.members(.passkeyAndDevice))
        let sender = PasskeyTransactionSender(
            signer: signer,
            account: account,
            client: client
        )

        _ = try await sender.transferSUI(amount: Self.amount, to: Self.recipient)

        let execution = try #require(await client.executions.first)
        let budget = SuiTransactionClientStub.gasUsed.gasBudget(gasPrice: 1000)
        let gasData = SuiGasData(payment: [coins[0].reference], owner: account, price: 1000, budget: budget)
        let expected = SuiTransactionData.transferSUI(amount: Self.amount, to: Self.recipient, sender: account, gasData: gasData)
        let signature = try SuiMultiSigSignature(serializedRepresentation: try #require(execution.signatures.first))
        #expect(await client.coinOwners == [account])
        #expect(execution.transaction == expected)
        #expect(signature.isValid(for: .transaction(expected.bcsRepresentation), signer: fixture.account.address))
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Asks the sponsor to pay gas for the aliased account, not the hybrid address")
    func sponsorsAliasedAccount() async throws {
        let fixture = try HybridAccountFixture()
        let account = SuiAddress.filled(with: 0xA1)
        let client = SuiTransactionClientStub(coins: [SuiCoin.filled(with: 0x01, balance: 3_000_000_000)])
        let sponsor = SuiTransactionSponsorStub()
        let signer = try HybridSigner(account: fixture.account, members: fixture.members(.passkeyAndDevice))
        let sender = PasskeyTransactionSender(
            signer: signer,
            account: account,
            client: client
        )

        _ = try await sender.transferSUI(amount: Self.amount, to: Self.recipient, sponsor: sponsor)

        let request = try #require(await sponsor.requests.first)
        let execution = try #require(await sponsor.executions.first)
        let signature = try SuiMultiSigSignature(serializedRepresentation: execution.senderSignature)
        #expect(request.sender == account)
        #expect(execution.transaction.gasData(ifRunning: request.kind, for: account) != nil)
        #expect(signature.isValid(for: .transaction(execution.transaction.bcsRepresentation), signer: fixture.account.address))
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Asks no key to sign a transaction that fails in simulation", .tags(.security))
    func stopsOnFailedSimulation() async throws {
        let fixture = try HybridAccountFixture()
        let client = SuiTransactionClientStub(coins: [SuiCoin.filled(with: 0x01, balance: .max)], simulationStatus: .failure("MoveAbort"))

        await #expect(throws: PasskeyTransactionError.simulationFailed("MoveAbort")) {
            try await Self.sender(fixture, client).transferSUI(amount: Self.amount, to: Self.recipient)
        }
        #expect(await fixture.authenticator.authenticationRequests.isEmpty)
        #expect(await client.executions.isEmpty)
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    private static func sender(_ fixture: HybridAccountFixture, _ client: SuiTransactionClientStub) throws -> PasskeyTransactionSender {
        let signer = try HybridSigner(account: fixture.account, members: fixture.members(.passkeyAndDevice))
        return PasskeyTransactionSender(signer: signer, client: client)
    }
}
#endif
