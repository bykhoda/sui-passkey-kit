import Foundation
@testable import SuiPasskeyKit
import SuiPasskeyTestSupport
import Testing

@Suite("Passkey account recoverer")
struct PasskeyAccountRecovererTests {
    @Test("Recovers and persists the account of an existing passkey")
    func recoversAndPersistsAccount() async throws {
        let passkey = try SoftwarePasskeyAuthenticatorFake()
        let expectedAccount = PasskeyAccount(
            credentialID: passkey.credentialID,
            publicKey: passkey.publicKey,
            relyingPartyID: passkey.relyingPartyID,
            userName: "alice"
        )
        let store = PasskeyAccountStoreMock(expecting: [.save(expectedAccount)])
        let recoverer = PasskeyAccountRecoverer(authenticator: passkey, store: store)

        let account = try await recoverer.recoverAccount(userName: "alice")

        #expect(account == expectedAccount)
        #expect(account.address == passkey.publicKey.suiAddress)
        #expect(await store.isSatisfied)
    }

    @Test("Lets the user pick any passkey, then asks the same one again with a new challenge")
    func requestsDiscoverableThenSameCredential() async throws {
        let passkey = try SoftwarePasskeyAuthenticatorFake()
        let recoverer = PasskeyAccountRecoverer(authenticator: passkey, store: InMemoryPasskeyAccountStore())

        _ = try await recoverer.recoverAccount(userName: "alice")

        let requests = await passkey.authenticationRequests
        #expect(requests.map(\.allowedCredentialIDs) == [[], [passkey.credentialID]])
        #expect(requests.map(\.challenge.count) == [32, 32])
        #expect(Set(requests.map(\.challenge)).count == 2)
    }

    @Test("Recovers the key even when both ceremonies sign the same challenge")
    func recoversFromRepeatedChallenge() async throws {
        let passkey = try SoftwarePasskeyAuthenticatorFake()
        let recoverer = PasskeyAccountRecoverer(
            authenticator: passkey,
            store: InMemoryPasskeyAccountStore(),
            randomGenerator: RandomDataGeneratorStub()
        )

        let account = try await recoverer.recoverAccount(userName: "alice")

        #expect(account.publicKey == passkey.publicKey)
    }

    @Test("Makes the account readable from the store")
    func makesAccountReadableFromStore() async throws {
        let store = InMemoryPasskeyAccountStore()
        let recoverer = PasskeyAccountRecoverer(authenticator: try SoftwarePasskeyAuthenticatorFake(), store: store)

        let account = try await recoverer.recoverAccount(userName: "alice")

        #expect(await store.accounts() == [account])
    }

    @Test("Leaves the store untouched when the user cancels")
    func leavesStoreUntouchedOnCancellation() async {
        let store = PasskeyAccountStoreMock()
        let recoverer = PasskeyAccountRecoverer(
            authenticator: PasskeyAuthenticatorStub(assertion: .failure(PasskeyAuthorizationError.cancelled)),
            store: store
        )

        await #expect(throws: PasskeyAuthorizationError.cancelled) {
            try await recoverer.recoverAccount(userName: "alice")
        }
        #expect(await store.isSatisfied)
    }

    @Test("Never persists a key the assertions do not single out", .tags(.security))
    func neverPersistsAmbiguousKey() async {
        let store = PasskeyAccountStoreMock()
        let recoverer = PasskeyAccountRecoverer(authenticator: PasskeyAuthenticatorStub(), store: store)

        await #expect(throws: PasskeyError.publicKeyNotRecovered) {
            try await recoverer.recoverAccount(userName: "alice")
        }
        #expect(await store.isSatisfied)
    }

    @Test("Verifies both ceremonies before persisting the recovered key", .tags(.security))
    func neverPersistsUnverifiedCeremony() async throws {
        let store = PasskeyAccountStoreMock()
        let recoverer = PasskeyAccountRecoverer(
            authenticator: try SoftwarePasskeyAuthenticatorFake(isUserVerified: false),
            store: store
        )

        await #expect(throws: PasskeyError.userNotVerified) {
            try await recoverer.recoverAccount(userName: "alice")
        }
        #expect(await store.isSatisfied)
    }

    @Test("Hands back the recovered account when saving it fails")
    func reportsRecoveredAccountWhenSaveFails() async throws {
        let failure = KeychainError.unexpectedStatus(-25_299)
        let passkey = try SoftwarePasskeyAuthenticatorFake()
        let recoverer = PasskeyAccountRecoverer(
            authenticator: passkey,
            store: PasskeyAccountStoreMock(failingWith: failure)
        )

        let error = await #expect(throws: PasskeyPersistenceError.self) {
            try await recoverer.recoverAccount(userName: "alice")
        }
        #expect(error?.account.publicKey == passkey.publicKey)
        #expect(error?.underlyingError as? KeychainError == failure)
    }
}
