#if compiler(>=6.2)
import Foundation
import SuiPasskeyKit
import SuiPasskeyTestSupport
import Testing

@Suite(
    "Devnet hybrid account",
    .enabled(if: ProcessInfo.processInfo.environment["SUI_DEVNET_TESTS"] == "1", "Set SUI_DEVNET_TESTS=1 to run against devnet"),
    .timeLimit(.minutes(3))
)
struct DevnetHybridAccountTests {
    private static let amount: UInt64 = 1_000_000

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("A Sui validator moves every coin of a passkey account to its hybrid account and accepts the passkey with the device key")
    func validatorAcceptsMoveAndHybridTransfer() async throws {
        let keys = try HybridKeys()
        let ledger = SuiDevnetLedger(client: keys.client)
        let recipient = try SuiDevnetLedger.randomAddress()
        try await SuiDevnetFaucet().fund(keys.passkey.account.address)
        let funded = try await splitCoin(of: keys, ledger: ledger)

        let move = try await PasskeyTransactionSender(signer: keys.passkey, client: keys.client).transferAllSUI(to: keys.account.address)

        let moved = try await ledger.coins(of: keys.account.address).map(\.balance).reduce(0, +)
        let left = try await ledger.coins(of: keys.passkey.account.address) { $0.isEmpty }
        let gas = move.gasUsed
        #expect(move.status == .success)
        #expect(Int(moved) == Int(funded) - Int(gas.computationCost) - Int(gas.storageCost) + Int(gas.storageRebate))
        #expect(left.isEmpty)

        let signer = try HybridSigner(account: keys.account, members: [.passkey(keys.passkey), .mldsa65(keys.device)])
        let transfer = try await PasskeyTransactionSender(signer: signer, client: keys.client)
            .transferSUI(amount: Self.amount, to: recipient)

        let received = try await ledger.coins(of: recipient)
        #expect(transfer.status == .success)
        #expect(received.map(\.balance) == [Self.amount])
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("A Sui validator moves every coin to the hybrid account for a sponsor and accepts the device and backup keys without the passkey")
    func validatorAcceptsSponsoredMoveAndRecovery() async throws {
        let keys = try HybridKeys()
        let ledger = SuiDevnetLedger(client: keys.client)
        let sponsor = try SuiDevnetSponsor(client: keys.client)
        let recipient = try SuiDevnetLedger.randomAddress()
        let faucet = SuiDevnetFaucet()
        try await faucet.fund(keys.passkey.account.address)
        try await faucet.fund(sponsor.address)
        let funded = try await splitCoin(of: keys, ledger: ledger)
        _ = try await ledger.coins(of: sponsor.address)

        let move = try await PasskeyTransactionSender(signer: keys.passkey, client: keys.client)
            .transferAllSUI(to: keys.account.address, sponsor: sponsor)

        let moved = try await ledger.coins(of: keys.account.address).map(\.balance).reduce(0, +)
        let left = try await ledger.coins(of: keys.passkey.account.address) { $0.isEmpty }
        #expect(move.status == .success)
        #expect(moved == funded)
        #expect(left.isEmpty)

        let signer = try HybridSigner(account: keys.account, members: [.mldsa65(keys.device), .mldsa65(keys.backup)])
        let transfer = try await PasskeyTransactionSender(signer: signer, client: keys.client)
            .transferSUI(amount: Self.amount, to: recipient, sponsor: sponsor)

        let received = try await ledger.coins(of: recipient)
        let remaining = try await ledger.coins(of: keys.account.address) { $0.map(\.balance).reduce(0, +) < funded }
        #expect(transfer.status == .success)
        #expect(received.map(\.balance) == [Self.amount])
        #expect(remaining.map(\.balance).reduce(0, +) == funded - Self.amount)
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    private func splitCoin(of keys: HybridKeys, ledger: SuiDevnetLedger) async throws -> UInt64 {
        let owner = keys.passkey.account.address
        _ = try await ledger.coins(of: owner)
        let split = try await PasskeyTransactionSender(signer: keys.passkey, client: keys.client)
            .transferSUI(amount: Self.amount, to: owner)
        try #require(split.status == .success)
        return try await ledger.coins(of: owner) { $0.count == 2 }.map(\.balance).reduce(0, +)
    }
}

@available(iOS 26, macOS 26, visionOS 26, *)
private struct HybridKeys {
    let client = SuiGraphQLClient(network: .devnet)
    let passkey: PasskeySigner
    let device: SoftwareMLDSA65Signer
    let backup: SoftwareMLDSA65Signer
    let account: HybridAccount

    init() throws {
        let authenticator = try SoftwarePasskeyAuthenticatorFake()
        passkey = PasskeySigner(account: authenticator.account(userName: "devnet"), authenticator: authenticator)
        device = try SoftwareMLDSA65Signer()
        backup = try SoftwareMLDSA65Signer()
        account = try HybridAccount(
            passkeyPublicKey: authenticator.publicKey,
            devicePublicKey: device.publicKey,
            backupPublicKey: backup.publicKey
        )
    }
}
#endif
