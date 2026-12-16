import Foundation
import SuiPasskeyKit
import SuiPasskeyTestSupport
import Testing

@Suite(
    "Devnet transfer",
    .enabled(if: ProcessInfo.processInfo.environment["SUI_DEVNET_TESTS"] == "1", "Set SUI_DEVNET_TESTS=1 to run against devnet"),
    .timeLimit(.minutes(1))
)
struct DevnetTransferTests {
    private static let amount: UInt64 = 1_000_000

    @Test("A Sui validator executes a transfer signed by a passkey")
    func validatorAcceptsPasskeySignature() async throws {
        let authenticator = try SoftwarePasskeyAuthenticatorFake()
        let account = authenticator.account(userName: "devnet")
        let client = SuiGraphQLClient(network: .devnet)
        let ledger = SuiDevnetLedger(client: client)
        let recipient = try SuiDevnetLedger.randomAddress()
        try await SuiDevnetFaucet().fund(account.address)
        _ = try await ledger.coins(of: account.address)

        let signer = PasskeySigner(account: account, authenticator: authenticator)

        let effects = try await PasskeyTransactionSender(signer: signer, client: client).transferSUI(amount: Self.amount, to: recipient)

        let received = try await ledger.coins(of: recipient)
        #expect(effects.status == .success)
        #expect(received.map(\.balance) == [Self.amount])
    }

    @Test("A Sui validator executes a sponsored transfer signed by a passkey and the sponsor")
    func validatorAcceptsSponsoredTransfer() async throws {
        let authenticator = try SoftwarePasskeyAuthenticatorFake()
        let account = authenticator.account(userName: "devnet")
        let client = SuiGraphQLClient(network: .devnet)
        let ledger = SuiDevnetLedger(client: client)
        let sponsor = try SuiDevnetSponsor(client: client)
        let recipient = try SuiDevnetLedger.randomAddress()
        let faucet = SuiDevnetFaucet()
        try await faucet.fund(account.address)
        try await faucet.fund(sponsor.address)
        let funded = try await ledger.coins(of: account.address).map(\.balance).reduce(0, +)
        _ = try await ledger.coins(of: sponsor.address)

        let signer = PasskeySigner(account: account, authenticator: authenticator)

        let effects = try await PasskeyTransactionSender(signer: signer, client: client)
            .transferSUI(amount: Self.amount, to: recipient, sponsor: sponsor)

        let received = try await ledger.coins(of: recipient)
        let remaining = try await client.suiCoins(owner: account.address).map(\.balance).reduce(0, +)
        #expect(effects.status == .success)
        #expect(received.map(\.balance) == [Self.amount])
        #expect(remaining == funded - Self.amount)
    }
}
