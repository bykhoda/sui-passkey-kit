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
        let randomBytes = Data((0..<SuiAddress.length).map { _ in UInt8.random(in: .min ... .max) })
        let recipient = try #require(SuiAddress(rawValue: randomBytes))
        try await SuiDevnetFaucet().fund(account.address)
        _ = try await coins(of: account.address, client: client)

        let signer = PasskeySigner(account: account, authenticator: authenticator)

        let effects = try await PasskeyTransactionSender(signer: signer, client: client).transferSUI(amount: Self.amount, to: recipient)

        let received = try await coins(of: recipient, client: client)
        #expect(effects.status == .success)
        #expect(received.map(\.balance) == [Self.amount])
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
