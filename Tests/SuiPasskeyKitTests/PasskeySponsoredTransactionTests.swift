import Foundation
@testable import SuiPasskeyKit
import SuiPasskeyTestSupport
import Testing

@Suite("Passkey sponsored transactions")
struct PasskeySponsoredTransactionTests {
    struct CoinSelection: Sendable, CustomTestStringConvertible {
        let balances: [UInt64]
        let amount: UInt64
        let expectedFills: [UInt8]

        var testDescription: String {
            "\(amount) from \(balances)"
        }
    }

    enum Tampering: CaseIterable, Sendable {
        case otherCommands
        case otherSender
        case senderPaysGas
    }

    private static let recipient = SuiAddress.filled(with: 0xCD)
    private static let amount: UInt64 = 3_500_000_000
    private static let coinSelections = [
        CoinSelection(balances: [5, 1, 3], amount: 4, expectedFills: [1]),
        CoinSelection(balances: [1, 2, 3], amount: 6, expectedFills: [3, 2, 1]),
        CoinSelection(balances: [1, 2], amount: 0, expectedFills: [2]),
        CoinSelection(balances: [.max, .max], amount: .max, expectedFills: [1]),
    ]

    @Test("Sends the account's coins in a transaction the sponsor pays gas for")
    func transfersWithSponsor() async throws {
        let authenticator = try SoftwarePasskeyAuthenticatorFake()
        let address = Self.account(for: authenticator).address
        let coins = [
            SuiCoin.filled(with: 0x01, balance: 1_000_000_000),
            SuiCoin.filled(with: 0x02, balance: 3_000_000_000),
            SuiCoin.filled(with: 0x03, balance: 500_000_000),
        ]
        let client = SuiTransactionClientStub(coins: coins)
        let sponsor = SuiTransactionSponsorStub()

        let effects = try await sender(authenticator, client).transferSUI(amount: Self.amount, to: Self.recipient, sponsor: sponsor)

        let kind = SuiTransactionKind.transferSUI(
            amount: Self.amount,
            to: Self.recipient,
            from: coins[1].reference,
            merging: [coins[0].reference]
        )
        let expected = SuiTransactionData(kind: kind, sender: address, gasData: SuiTransactionSponsorStub.gasData)
        let execution = try #require(await sponsor.executions.first)
        let signature = try PasskeySignature(serializedRepresentation: execution.senderSignature)
        #expect(await sponsor.requests.map(\.kind) == [kind])
        #expect(await sponsor.requests.map(\.sender) == [address])
        #expect(await client.simulatedTransactions == [expected])
        #expect(execution.transaction == expected)
        #expect(signature.isValid(for: .transaction(expected.bcsRepresentation), signer: address))
        #expect(effects.digest == expected.digest)
        #expect(await client.executions.isEmpty)
    }

    @Test(
        "Takes the fewest of the largest coins that cover the amount",
        arguments: Self.coinSelections
    )
    func selectsFewestLargestCoins(selection: CoinSelection) async throws {
        let coins = selection.balances.enumerated().map { SuiCoin.filled(with: UInt8($0.offset + 1), balance: $0.element) }
        let sponsor = SuiTransactionSponsorStub()

        _ = try await sender(try SoftwarePasskeyAuthenticatorFake(), SuiTransactionClientStub(coins: coins))
            .transferSUI(amount: selection.amount, to: Self.recipient, sponsor: sponsor)

        let references = selection.expectedFills.map { SuiCoin.filled(with: $0, balance: 0).reference }
        let kind = SuiTransactionKind.transferSUI(
            amount: selection.amount,
            to: Self.recipient,
            from: references[0],
            merging: Array(references.dropFirst())
        )
        #expect(await sponsor.requests.map(\.kind) == [kind])
    }

    @Test("Refuses a transfer the coins cannot cover before asking the sponsor", arguments: [[UInt64](), [1_000_000_000, 2_000_000_000]])
    func refusesInsufficientBalance(balances: [UInt64]) async throws {
        let authenticator = try SoftwarePasskeyAuthenticatorFake()
        let coins = balances.enumerated().map { SuiCoin.filled(with: UInt8($0.offset + 1), balance: $0.element) }
        let sponsor = SuiTransactionSponsorStub()

        await #expect(throws: PasskeyTransactionError.insufficientBalance(required: Self.amount, available: balances.reduce(0, +))) {
            try await sender(authenticator, SuiTransactionClientStub(coins: coins))
                .transferSUI(amount: Self.amount, to: Self.recipient, sponsor: sponsor)
        }
        #expect(await sponsor.requests.isEmpty)
        #expect(await authenticator.authenticationRequests.isEmpty)
    }

    @Test("Does not sign what the sponsor changed", .tags(.security), arguments: Tampering.allCases)
    func refusesTamperedTransaction(tampering: Tampering) async throws {
        let authenticator = try SoftwarePasskeyAuthenticatorFake()
        let client = SuiTransactionClientStub(coins: [SuiCoin.filled(with: 0x01, balance: .max)])
        let sponsor = SuiTransactionSponsorStub { kind, sender in
            Self.tampered(kind: kind, sender: sender, by: tampering)
        }

        await #expect(throws: PasskeyTransactionError.sponsorshipMismatch) {
            try await sender(authenticator, client).transferSUI(amount: Self.amount, to: Self.recipient, sponsor: sponsor)
        }
        #expect(await authenticator.authenticationRequests.isEmpty)
        #expect(await client.simulatedTransactions.isEmpty)
        #expect(await sponsor.executions.isEmpty)
    }

    @Test("Does not sign a sponsored transaction that fails in simulation", .tags(.security))
    func stopsOnFailedSimulation() async throws {
        let authenticator = try SoftwarePasskeyAuthenticatorFake()
        let client = SuiTransactionClientStub(coins: [SuiCoin.filled(with: 0x01, balance: .max)], simulationStatus: .failure("MoveAbort"))
        let sponsor = SuiTransactionSponsorStub()

        await #expect(throws: PasskeyTransactionError.simulationFailed("MoveAbort")) {
            try await sender(authenticator, client).transferSUI(amount: Self.amount, to: Self.recipient, sponsor: sponsor)
        }
        #expect(await authenticator.authenticationRequests.isEmpty)
        #expect(await sponsor.executions.isEmpty)
    }

    @Test("Rejects effects the sponsor reports for another transaction", .tags(.security))
    func rejectsForeignEffects() async throws {
        let foreign = SuiTransactionEffects(digest: "Other", status: .success, gasUsed: SuiTransactionClientStub.gasUsed)
        let client = SuiTransactionClientStub(coins: [SuiCoin.filled(with: 0x01, balance: .max)])

        await #expect(throws: PasskeyTransactionError.unexpectedEffects(digest: "Other")) {
            try await sender(try SoftwarePasskeyAuthenticatorFake(), client)
                .transferSUI(amount: Self.amount, to: Self.recipient, sponsor: SuiTransactionSponsorStub(execution: .effects(foreign)))
        }
    }

    @Test("Surfaces a sponsored execution that failed on chain with its digest and reason")
    func surfacesFailedExecution() async throws {
        let client = SuiTransactionClientStub(coins: [SuiCoin.filled(with: 0x01, balance: .max)])
        let sponsor = SuiTransactionSponsorStub(execution: .matchingDigest(.failure("InsufficientCoinBalance")))

        let error = await #expect(throws: PasskeyTransactionError.self) {
            try await sender(try SoftwarePasskeyAuthenticatorFake(), client)
                .transferSUI(amount: Self.amount, to: Self.recipient, sponsor: sponsor)
        }

        let digest = try #require(await sponsor.executions.first?.transaction.digest)
        #expect(error == .executionFailed(digest: digest, message: "InsufficientCoinBalance"))
    }

    private static func tampered(kind: SuiTransactionKind, sender: SuiAddress, by tampering: Tampering) -> SuiTransactionData {
        let gasData = SuiTransactionSponsorStub.gasData
        switch tampering {
        case .otherCommands:
            return SuiTransactionData(kind: .transferSUI(amount: amount, to: .filled(with: 0xEE)), sender: sender, gasData: gasData)
        case .otherSender:
            return SuiTransactionData(kind: kind, sender: .filled(with: 0xEE), gasData: gasData)
        case .senderPaysGas:
            let senderGas = SuiGasData(payment: gasData.payment, owner: sender, price: gasData.price, budget: gasData.budget)
            return SuiTransactionData(kind: kind, sender: sender, gasData: senderGas)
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
