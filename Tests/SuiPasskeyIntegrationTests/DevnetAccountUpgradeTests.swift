#if compiler(>=6.2)
import Foundation
import SuiPasskeyKit
import SuiPasskeyTestSupport
import Testing

@Suite(
    "Devnet account upgrade",
    .enabled(if: ProcessInfo.processInfo.environment["SUI_DEVNET_TESTS"] == "1", "Set SUI_DEVNET_TESTS=1 to run against devnet"),
    .timeLimit(.minutes(3))
)
struct DevnetAccountUpgradeTests {
    private static let amount: UInt64 = 1_000_000

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("A Sui validator lets the hybrid account take over a passkey account at the same address and refuses the passkey alone")
    func validatorAcceptsUpgradedAccount() async throws {
        let keys = try HybridKeys()
        let ledger = SuiDevnetLedger(client: keys.client)
        let address = keys.passkey.account.address
        let recipient = try SuiDevnetLedger.randomAddress()
        try await SuiDevnetFaucet().fund(address)
        let funded = try await ledger.coins(of: address).map(\.balance).reduce(0, +)
        let signer = try HybridSigner(account: keys.account, members: [.passkey(keys.passkey), .mldsa65(keys.device)])
        let upgrader = PasskeyAccountUpgrader(
            passkey: keys.passkey,
            hybrid: signer,
            client: keys.client
        )

        let upgrade = try await upgrader.upgrade()

        let aliases = try await ledger.aliases(of: address) { $0 == [keys.account.address] }
        _ = try await ledger.coins(of: address) { $0.map(\.balance).reduce(0, +) < funded }
        #expect(upgrade.status == .success)
        #expect(aliases == [keys.account.address])

        let rejection = await #expect(throws: SuiGraphQLError.self) {
            try await PasskeyTransactionSender(signer: keys.passkey, client: keys.client)
                .transferSUI(amount: Self.amount, to: recipient)
        }
        guard case .rejected(let messages) = rejection else {
            Issue.record("Expected the node to reject the passkey signature, got \(String(describing: rejection))")
            return
        }
        #expect(messages.contains { $0.contains(keys.account.address.description) })
        await #expect(throws: PasskeyAccountUpgradeError.alreadyUpgraded) {
            try await upgrader.upgrade()
        }

        let transfer = try await PasskeyTransactionSender(signer: signer, account: address, client: keys.client)
            .transferSUI(amount: Self.amount, to: recipient)

        let received = try await ledger.coins(of: recipient)
        #expect(transfer.status == .success)
        #expect(received.map(\.balance) == [Self.amount])
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("A Sui validator accepts the device and backup keys without the passkey for an upgraded account with a sponsor")
    func validatorAcceptsRecoveryOfUpgradedAccount() async throws {
        let keys = try HybridKeys()
        let ledger = SuiDevnetLedger(client: keys.client)
        let sponsor = try SuiDevnetSponsor(client: keys.client)
        let address = keys.passkey.account.address
        let recipient = try SuiDevnetLedger.randomAddress()
        let faucet = SuiDevnetFaucet()
        try await faucet.fund(address)
        try await faucet.fund(sponsor.address)
        let funded = try await ledger.coins(of: address).map(\.balance).reduce(0, +)
        _ = try await ledger.coins(of: sponsor.address)
        let daily = try HybridSigner(account: keys.account, members: [.passkey(keys.passkey), .mldsa65(keys.device)])
        let upgrade = try await PasskeyAccountUpgrader(passkey: keys.passkey, hybrid: daily, client: keys.client).upgrade()
        _ = try await ledger.aliases(of: address) { $0 == [keys.account.address] }
        let upgraded = try await ledger.coins(of: address) { $0.map(\.balance).reduce(0, +) < funded }
            .map(\.balance)
            .reduce(0, +)
        try #require(upgrade.status == .success)

        let recovery = try HybridSigner(account: keys.account, members: [.mldsa65(keys.device), .mldsa65(keys.backup)])
        let transfer = try await PasskeyTransactionSender(signer: recovery, account: address, client: keys.client)
            .transferSUI(amount: Self.amount, to: recipient, sponsor: sponsor)

        let received = try await ledger.coins(of: recipient)
        let remaining = try await ledger.coins(of: address) { $0.map(\.balance).reduce(0, +) < upgraded }
        #expect(transfer.status == .success)
        #expect(received.map(\.balance) == [Self.amount])
        #expect(remaining.map(\.balance).reduce(0, +) == upgraded - Self.amount)
    }
}
#endif
