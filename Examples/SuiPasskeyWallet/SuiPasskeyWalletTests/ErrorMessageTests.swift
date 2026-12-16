import Foundation
import Security
import SuiPasskeyKit
@testable import SuiPasskeyWallet
import Testing

@Suite("Error message")
struct ErrorMessageTests {
    @Test("A dismissed sheet or a cancelled task shows no alert", arguments: [
        PasskeyAuthorizationError.cancelled as any Error,
        CancellationError(),
    ])
    func cancellation(error: any Error) {
        #expect(ErrorMessage.text(for: error) == nil)
    }

    @Test("Other authorization errors are shown")
    func authorizationFailure() {
        #expect(ErrorMessage.text(for: PasskeyAuthorizationError.failed(domain: "com.apple.AuthenticationServices", code: 1004)) != nil)
    }

    @Test("Transaction errors name the amounts and the transaction")
    func transactionErrors() {
        let insufficient = ErrorMessage.text(for: PasskeyTransactionError.insufficientBalance(required: 1_500_000_000, available: 1))
        let failed = ErrorMessage.text(for: PasskeyTransactionError.executionFailed(digest: "abc", message: "MoveAbort"))

        #expect(insufficient == "The transfer and its gas need 1.5 SUI, but the account holds 0.000000001 SUI.")
        #expect(failed?.contains("abc") == true)
        #expect(failed?.contains("MoveAbort") == true)
    }

    @Test("A sponsor mismatch says that nothing was signed")
    func sponsorshipMismatch() {
        #expect(ErrorMessage.text(for: PasskeyTransactionError.sponsorshipMismatch)?.contains("nothing was signed") == true)
    }

    @Test("A faucet refusal carries the status and the faucet's explanation")
    func faucetFailure() {
        let limited = ErrorMessage.text(for: DevnetFaucet.Failure(statusCode: 429, body: "Too many requests"))
        let unreachable = ErrorMessage.text(for: DevnetFaucet.Failure(statusCode: nil, body: nil))

        #expect(limited == "The devnet faucet refused the request (HTTP 429). Too many requests")
        #expect(unreachable == "The devnet faucet refused the request (no HTTP response). Try again later.")
    }

    @Test("An account that could not be saved is named, so it is not lost silently")
    func persistenceFailure() async throws {
        let authenticator = SoftwarePasskeyAuthenticator(
            relyingPartyID: WalletConfiguration.softwareRelyingPartyID,
            keyStore: InMemorySoftwareKeyStore()
        )
        let error = await #expect(throws: PasskeyPersistenceError.self) {
            try await PasskeyRegistrar(authenticator: authenticator, store: FailingAccountStore()).register(userName: "alice")
        }

        let account = try #require(error?.account)
        #expect(ErrorMessage.text(for: try #require(error))?.contains(account.address.description) == true)
    }
}

private struct FailingAccountStore: PasskeyAccountStore {
    func accounts() -> [PasskeyAccount] {
        []
    }

    func save(_ account: PasskeyAccount) throws {
        throw KeychainSoftwareKeyStore.Failure.status(errSecInteractionNotAllowed)
    }

    func removeAccount(credentialID: Data) {}
}
