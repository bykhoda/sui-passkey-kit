import Foundation
import SuiPasskeyKit
@testable import SuiPasskeyWallet
import Testing

@Suite("Software passkey authenticator")
struct SoftwarePasskeyAuthenticatorTests {
    private let relyingPartyID = WalletConfiguration.softwareRelyingPartyID
    private let authenticator: SoftwarePasskeyAuthenticator

    init() {
        authenticator = SoftwarePasskeyAuthenticator(relyingPartyID: relyingPartyID, keyStore: InMemorySoftwareKeyStore())
    }

    @Test("PasskeyRegistrar accepts its registrations and saves the account")
    func registrationPassesVerification() async throws {
        let store = InMemoryAccountStore()

        let account = try await PasskeyRegistrar(authenticator: authenticator, store: store).register(userName: "alice")

        #expect(account.relyingPartyID == relyingPartyID)
        #expect(account.userName == "alice")
        #expect(await store.accounts() == [account])
    }

    @Test("Its signatures verify as a Sui validator checks them")
    func signatureVerifies() async throws {
        let account = try await PasskeyRegistrar(authenticator: authenticator, store: InMemoryAccountStore()).register(userName: "alice")
        let message = Data("hello".utf8)

        let signature = try await PasskeySigner(account: account, authenticator: authenticator).signPersonalMessage(message)

        try signature.verify(.personalMessage(message), signer: account.address)
    }

    @Test("PasskeyAccountRecoverer recovers the newest key")
    func recoveryFindsNewestKey() async throws {
        let registrar = PasskeyRegistrar(authenticator: authenticator, store: InMemoryAccountStore())
        _ = try await registrar.register(userName: "old")
        let newest = try await registrar.register(userName: "new")

        let recovered = try await PasskeyAccountRecoverer(authenticator: authenticator, store: InMemoryAccountStore())
            .recoverAccount(userName: "new")

        #expect(recovered == newest)
    }

    @Test("An unknown credential ends the ceremony like a dismissed sheet")
    func unknownCredentialIsCancelled() async throws {
        _ = try await PasskeyRegistrar(authenticator: authenticator, store: InMemoryAccountStore()).register(userName: "alice")

        await #expect(throws: PasskeyAuthorizationError.cancelled) {
            try await authenticator.authenticate(challenge: Data(count: 32), allowedCredentialIDs: [Data(count: 16)])
        }
    }

    @Test("Without keys there is nothing to sign with")
    func emptyStoreIsCancelled() async {
        await #expect(throws: PasskeyAuthorizationError.cancelled) {
            try await authenticator.authenticate(challenge: Data(count: 32), allowedCredentialIDs: [])
        }
    }
}
