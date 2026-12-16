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
    private struct CoinsDidNotArrive: Error {
        let owner: SuiAddress
    }

    private static let amount: UInt64 = 1_000_000
    private static let coinPollAttempts = 20

    @Test("A Sui validator executes a transfer signed by a passkey")
    func validatorAcceptsPasskeySignature() async throws {
        let authenticator = try SoftwarePasskeyAuthenticatorFake()
        let account = PasskeyAccount(
            credentialID: authenticator.credentialID,
            publicKey: authenticator.publicKey,
            relyingPartyID: authenticator.relyingPartyID,
            userName: "devnet"
        )
        let client = SuiGraphQLClient(network: .devnet)
        let recipient = try Self.randomAddress()
        try await SuiDevnetFaucet().fund(account.address)
        _ = try await coins(of: account.address, client: client)

        let signer = PasskeySigner(account: account, authenticator: authenticator)

        let effects = try await PasskeyTransactionSender(signer: signer, client: client).transferSUI(amount: Self.amount, to: recipient)

        let received = try await coins(of: recipient, client: client)
        #expect(effects.status == .success)
        #expect(received.map(\.balance) == [Self.amount])
    }

    @Test("A Sui validator executes a sponsored transfer signed by a passkey and the sponsor")
    func validatorAcceptsSponsoredTransfer() async throws {
        let authenticator = try SoftwarePasskeyAuthenticatorFake()
        let account = PasskeyAccount(
            credentialID: authenticator.credentialID,
            publicKey: authenticator.publicKey,
            relyingPartyID: authenticator.relyingPartyID,
            userName: "devnet"
        )
        let client = SuiGraphQLClient(network: .devnet)
        let sponsor = try SuiDevnetSponsor(client: client)
        let recipient = try Self.randomAddress()
        let faucet = SuiDevnetFaucet()
        try await faucet.fund(account.address)
        try await faucet.fund(sponsor.address)
        let funded = try await coins(of: account.address, client: client).map(\.balance).reduce(0, +)
        _ = try await coins(of: sponsor.address, client: client)

        let signer = PasskeySigner(account: account, authenticator: authenticator)

        let effects = try await PasskeyTransactionSender(signer: signer, client: client)
            .transferSUI(amount: Self.amount, to: recipient, sponsor: sponsor)

        let received = try await coins(of: recipient, client: client)
        let remaining = try await client.suiCoins(owner: account.address).map(\.balance).reduce(0, +)
        #expect(effects.status == .success)
        #expect(received.map(\.balance) == [Self.amount])
        #expect(remaining == funded - Self.amount)
    }

    private static func randomAddress() throws -> SuiAddress {
        let randomBytes = Data((0..<SuiAddress.length).map { _ in UInt8.random(in: .min ... .max) })
        return try #require(SuiAddress(rawValue: randomBytes))
    }

    private func coins(of owner: SuiAddress, client: SuiGraphQLClient) async throws -> [SuiCoin] {
        for _ in 0..<Self.coinPollAttempts {
            let coins = try await client.suiCoins(owner: owner)
            if !coins.isEmpty {
                return coins
            }
            try await Task.sleep(for: .seconds(1))
        }
        throw CoinsDidNotArrive(owner: owner)
    }
}
