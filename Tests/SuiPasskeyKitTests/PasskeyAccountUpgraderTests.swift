import Foundation
@testable import SuiPasskeyKit
import SuiPasskeyTestSupport
import Testing

@Suite("Passkey account upgrade")
struct PasskeyAccountUpgraderTests {
    private static let account = SuiAddress.filled(with: 0xA1)
    private static let hybrid = SuiAddress.filled(with: 0xB2)
    private static let stranger = SuiAddress.filled(with: 0xC3)
    private static let passkeySignature = Data([0x06, 0x01])
    private static let hybridSignature = Data([0x03, 0x02])
    private static let stateVersion: UInt64 = 830_599_660
    private static let maximumAliasReads = 3
    private static let coins = [SuiCoin.filled(with: 0x01, balance: 9_000_000_000)]
    private static let object = SuiSharedObjectReference(
        objectID: AddressAliasModule.aliasesObjectID(of: account),
        initialSharedVersion: 8
    )
    private static let disabled = SuiAddressAliases(address: account)
    private static let hybridOnly = SuiTransactionKind.replaceAddressAliases(
        with: [hybrid],
        in: object
    )

    @Test("Enables aliases and adds the hybrid account with the passkey, then leaves only the hybrid account with its signature")
    func upgradesFromScratch() async throws {
        let client = Self.client(aliasReads: [Self.disabled, Self.aliases([Self.account]), Self.aliases([Self.account, Self.hybrid])])
        let signers = Self.signers()

        let effects = try await Self.upgrader(client, signers).upgrade()

        let executions = await client.executions
        try #require(executions.count == 3)
        #expect(Self.runs(executions[0].transaction, .enableAddressAliases(stateInitialSharedVersion: Self.stateVersion)))
        #expect(Self.runs(executions[1].transaction, .addAddressAlias(Self.hybrid, to: Self.object)))
        #expect(Self.runs(executions[2].transaction, Self.hybridOnly))
        #expect(executions.map(\.signatures) == [[Self.passkeySignature], [Self.passkeySignature], [Self.hybridSignature]])
        #expect(effects.digest == executions[2].transaction.digest)
        #expect(await signers.passkey.signedTransactions.count == 2)
        #expect(await signers.hybrid.signedTransactions == [executions[2].transaction.bcsRepresentation])
    }

    @Test("Skips enabling aliases when the account already did")
    func skipsEnabling() async throws {
        let client = Self.client(aliasReads: [Self.aliases([Self.account]), Self.aliases([Self.account, Self.hybrid])])

        _ = try await Self.upgrader(client, Self.signers()).upgrade()

        let executions = await client.executions
        try #require(executions.count == 2)
        #expect(Self.runs(executions[0].transaction, .addAddressAlias(Self.hybrid, to: Self.object)))
        #expect(Self.runs(executions[1].transaction, Self.hybridOnly))
    }

    @Test("Only replaces the alias set when the hybrid account is already an alias")
    func onlyReplacesAliases() async throws {
        let client = Self.client(aliasReads: [Self.aliases([Self.account, Self.hybrid])])
        let signers = Self.signers()

        _ = try await Self.upgrader(client, signers).upgrade()

        let executions = await client.executions
        try #require(executions.count == 1)
        #expect(Self.runs(executions[0].transaction, Self.hybridOnly))
        #expect(await signers.passkey.signedTransactions.isEmpty)
    }

    @Test("Refuses an account the hybrid account already took over")
    func refusesUpgradedAccount() async throws {
        let client = Self.client(aliasReads: [Self.aliases([Self.hybrid])])

        await #expect(throws: PasskeyAccountUpgradeError.alreadyUpgraded) {
            try await Self.upgrader(client, Self.signers()).upgrade()
        }

        #expect(await client.executions.isEmpty)
        #expect(await client.simulatedTransactions.isEmpty)
    }

    @Test(
        "Refuses to leave other aliases able to sign for the account",
        .tags(.security),
        arguments: [
            [Self.account, Self.stranger],
            [Self.account, Self.hybrid, Self.stranger],
            [Self.stranger],
        ]
    )
    func refusesOtherAliases(aliases: [SuiAddress]) async throws {
        let client = Self.client(aliasReads: [Self.aliases(aliases)])
        let signers = Self.signers()

        await #expect(throws: PasskeyAccountUpgradeError.otherAliases([Self.stranger])) {
            try await Self.upgrader(client, signers).upgrade()
        }

        #expect(await client.executions.isEmpty)
        #expect(await signers.passkey.signedTransactions.isEmpty)
        #expect(await signers.hybrid.signedTransactions.isEmpty)
    }

    @Test(
        "Stops when another alias shows up while waiting for the network",
        .tags(.security),
        arguments: [
            [Self.disabled, Self.aliases([Self.account, Self.stranger])],
            [Self.aliases([Self.account]), Self.aliases([Self.account, Self.hybrid, Self.stranger])],
        ]
    )
    func stopsOnAliasAddedMeanwhile(aliasReads: [SuiAddressAliases]) async throws {
        let client = Self.client(aliasReads: aliasReads)
        let signers = Self.signers()

        await #expect(throws: PasskeyAccountUpgradeError.otherAliases([Self.stranger])) {
            try await Self.upgrader(client, signers).upgrade()
        }

        #expect(await client.executions.count == 1)
        #expect(await signers.hybrid.signedTransactions.isEmpty)
    }

    @Test("Never removes the passkey until the network shows the hybrid account as an alias", .tags(.security))
    func waitsForHybridAlias() async throws {
        let client = Self.client(aliasReads: [Self.aliases([Self.account])])
        let signers = Self.signers()

        await #expect(throws: PasskeyAccountUpgradeError.aliasesOutOfDate) {
            try await Self.upgrader(client, signers).upgrade()
        }

        let executions = await client.executions
        try #require(executions.count == 1)
        #expect(Self.runs(executions[0].transaction, .addAddressAlias(Self.hybrid, to: Self.object)))
        #expect(await client.aliasReadCount == 1 + Self.maximumAliasReads)
        #expect(await signers.hybrid.signedTransactions.isEmpty)
    }

    @Test("Stops after enabling aliases when the network does not show the alias set")
    func waitsForAliasSet() async throws {
        let client = Self.client(aliasReads: [Self.disabled])

        await #expect(throws: PasskeyAccountUpgradeError.aliasesOutOfDate) {
            try await Self.upgrader(client, Self.signers()).upgrade()
        }

        let executions = await client.executions
        try #require(executions.count == 1)
        #expect(Self.runs(executions[0].transaction, .enableAddressAliases(stateInitialSharedVersion: Self.stateVersion)))
    }

    @Test("Keeps the passkey when adding the hybrid account fails on chain", .tags(.security))
    func keepsPasskeyWhenAddFails() async throws {
        let client = SuiTransactionClientStub(
            coins: Self.coins,
            execution: .matchingDigest(.failure("abort")),
            aliasReads: [Self.aliases([Self.account])],
            aliasStateVersion: Self.stateVersion
        )
        let signers = Self.signers()

        await #expect(throws: PasskeyTransactionError.self) {
            try await Self.upgrader(client, signers).upgrade()
        }

        #expect(await client.executions.count == 1)
        #expect(await signers.hybrid.signedTransactions.isEmpty)
    }

    @Test("Signs nothing more once the task is cancelled")
    func stopsWhenCancelled() async throws {
        let client = Self.client(aliasReads: [Self.aliases([Self.account]), Self.aliases([Self.account, Self.hybrid])])
        let signers = Self.signers(cancelsTaskOnPasskeySign: true)
        let upgrade = Task {
            try await Self.upgrader(client, signers).upgrade()
        }

        await #expect(throws: CancellationError.self) {
            try await upgrade.value
        }

        #expect(await client.executions.count == 1)
        #expect(await signers.hybrid.signedTransactions.isEmpty)
    }

    private static func aliases(_ aliases: [SuiAddress]) -> SuiAddressAliases {
        SuiAddressAliases(
            address: account,
            aliases: aliases,
            object: object
        )
    }

    private static func client(aliasReads: [SuiAddressAliases]) -> SuiTransactionClientStub {
        SuiTransactionClientStub(
            coins: coins,
            aliasReads: aliasReads,
            aliasStateVersion: stateVersion
        )
    }

    private static func signers(
        cancelsTaskOnPasskeySign: Bool = false
    ) -> (passkey: SuiTransactionSignerStub, hybrid: SuiTransactionSignerStub) {
        (
            SuiTransactionSignerStub(
                sender: account,
                signature: passkeySignature,
                cancelsTaskOnSign: cancelsTaskOnPasskeySign
            ),
            SuiTransactionSignerStub(
                sender: hybrid,
                signature: hybridSignature
            )
        )
    }

    private static func upgrader(
        _ client: SuiTransactionClientStub,
        _ signers: (passkey: SuiTransactionSignerStub, hybrid: SuiTransactionSignerStub)
    ) -> PasskeyAccountUpgrader {
        PasskeyAccountUpgrader(
            passkey: signers.passkey,
            hybrid: signers.hybrid,
            client: client,
            aliasReadInterval: .zero,
            maximumAliasReads: maximumAliasReads
        )
    }

    private static func runs(_ transaction: SuiTransactionData, _ kind: SuiTransactionKind) -> Bool {
        transaction.gasData(ifRunning: kind, for: account)?.owner == account
    }
}
