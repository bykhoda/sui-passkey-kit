import Foundation
@testable import SuiPasskeyKit
import SuiPasskeyTestSupport
import Testing

@Suite("Passkey transfer of every coin")
struct PasskeyTransferAllTests {
    @Test("Sends every coin to the hybrid address with gas paid from them")
    func transfersAllWithOwnGas() async throws {
        let authenticator = try SoftwarePasskeyAuthenticatorFake()
        let address = Self.account(for: authenticator).address
        let recipient = try Self.hybridAddress()
        let coins = [SuiCoin.filled(with: 0x01, balance: 3_000_000_000), SuiCoin.filled(with: 0x02, balance: 9_000_000_000)]
        let client = SuiTransactionClientStub(gasPrice: 750, coins: coins)

        let effects = try await Self.sender(authenticator, client).transferAllSUI(to: recipient)

        let execution = try #require(await client.executions.first)
        let budget = SuiTransactionClientStub.gasUsed.gasBudget(gasPrice: 750)
        let gasData = SuiGasData(payment: [coins[1].reference, coins[0].reference], owner: address, price: 750, budget: budget)
        let expected = SuiTransactionData.transferAllSUI(to: recipient, sender: address, gasData: gasData)
        let draftGasData = SuiGasData(payment: [], owner: address, price: 750, budget: SuiGasData.maximumBudget)
        let signature = try PasskeySignature(serializedRepresentation: try #require(execution.signatures.first))
        #expect(await client.simulatedTransactions == [.transferAllSUI(to: recipient, sender: address, gasData: draftGasData)])
        #expect(execution.transaction == expected)
        #expect(effects.digest == expected.digest)
        #expect(signature.isValid(for: .transaction(expected.bcsRepresentation), signer: address))
    }

    @Test("Refuses to sign when the coins cannot cover the gas budget", arguments: [[UInt64](), [1_000_000]])
    func refusesBalanceBelowBudget(balances: [UInt64]) async throws {
        let authenticator = try SoftwarePasskeyAuthenticatorFake()
        let coins = balances.enumerated().map { SuiCoin.filled(with: UInt8($0.offset + 1), balance: $0.element) }
        let client = SuiTransactionClientStub(coins: coins)
        let budget = SuiTransactionClientStub.gasUsed.gasBudget(gasPrice: 1000)

        await #expect(throws: PasskeyTransactionError.insufficientBalance(required: budget, available: balances.reduce(0, +))) {
            try await Self.sender(authenticator, client).transferAllSUI(to: Self.hybridAddress())
        }
        #expect(await authenticator.authenticationRequests.isEmpty)
        #expect(await client.executions.isEmpty)
    }

    @Test("Does not ask the passkey to sign a transfer of every coin that fails in simulation", .tags(.security))
    func stopsOnFailedSimulation() async throws {
        let authenticator = try SoftwarePasskeyAuthenticatorFake()
        let client = SuiTransactionClientStub(coins: [SuiCoin.filled(with: 0x01, balance: .max)], simulationStatus: .failure("MoveAbort"))

        await #expect(throws: PasskeyTransactionError.simulationFailed("MoveAbort")) {
            try await Self.sender(authenticator, client).transferAllSUI(to: Self.hybridAddress())
        }
        #expect(await authenticator.authenticationRequests.isEmpty)
    }

    @Test("Refuses a gas price above the protocol maximum before a transfer of every coin", .tags(.security))
    func refusesExcessiveGasPrice() async throws {
        let authenticator = try SoftwarePasskeyAuthenticatorFake()
        let client = SuiTransactionClientStub(gasPrice: SuiGasData.maximumPrice + 1, coins: [SuiCoin.filled(with: 0x01, balance: .max)])

        await #expect(throws: PasskeyTransactionError.gasPriceTooHigh(SuiGasData.maximumPrice + 1)) {
            try await Self.sender(authenticator, client).transferAllSUI(to: Self.hybridAddress())
        }
        #expect(await authenticator.authenticationRequests.isEmpty)
        #expect(await client.simulatedTransactions.isEmpty)
    }

    @Test("Merges every coin, largest first, and sends it while the sponsor pays gas")
    func transfersAllWithSponsor() async throws {
        let authenticator = try SoftwarePasskeyAuthenticatorFake()
        let address = Self.account(for: authenticator).address
        let recipient = try Self.hybridAddress()
        let coins = [
            SuiCoin.filled(with: 0x01, balance: 1_000_000_000),
            SuiCoin.filled(with: 0x02, balance: 3_000_000_000),
            SuiCoin.filled(with: 0x03, balance: 500_000_000),
        ]
        let client = SuiTransactionClientStub(coins: coins)
        let sponsor = SuiTransactionSponsorStub()

        _ = try await Self.sender(authenticator, client).transferAllSUI(to: recipient, sponsor: sponsor)

        let kind = SuiTransactionKind.transferAllSUI(
            to: recipient,
            from: coins[1].reference,
            merging: [coins[0].reference, coins[2].reference]
        )
        let request = try #require(await sponsor.requests.first)
        let execution = try #require(await sponsor.executions.first)
        let signature = try PasskeySignature(serializedRepresentation: execution.senderSignature)
        #expect(request.kind == kind)
        #expect(request.sender == address)
        #expect(signature.isValid(for: .transaction(execution.transaction.bcsRepresentation), signer: address))
        #expect(await client.executions.isEmpty)
    }

    @Test("Asks no sponsor and no passkey when there is nothing to send", arguments: [[UInt64](), [0, 0]])
    func refusesEmptyAccountWithSponsor(balances: [UInt64]) async throws {
        let authenticator = try SoftwarePasskeyAuthenticatorFake()
        let coins = balances.enumerated().map { SuiCoin.filled(with: UInt8($0.offset + 1), balance: $0.element) }
        let sponsor = SuiTransactionSponsorStub()

        await #expect(throws: PasskeyTransactionError.insufficientBalance(required: 1, available: 0)) {
            try await Self.sender(authenticator, SuiTransactionClientStub(coins: coins))
                .transferAllSUI(to: Self.hybridAddress(), sponsor: sponsor)
        }
        #expect(await sponsor.requests.isEmpty)
        #expect(await authenticator.authenticationRequests.isEmpty)
    }

    private static func sender(
        _ authenticator: SoftwarePasskeyAuthenticatorFake,
        _ client: SuiTransactionClientStub
    ) -> PasskeyTransactionSender {
        let signer = PasskeySigner(account: account(for: authenticator), authenticator: authenticator)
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

    private static func hybridAddress() throws -> SuiAddress {
        let vector = try #require(ConformanceVectors.shared.multiSigs.first)
        return try #require(SuiAddress(vector.suiAddress))
    }
}
