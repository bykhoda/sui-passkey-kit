import Foundation
@testable import SuiPasskeyKit
import SuiPasskeyTestSupport
import Testing

@Suite("Passkey registrar")
struct PasskeyRegistrarTests {
    private let vectors = ConformanceVectors.shared

    @Test("Registers and persists the attested account", .tags(.conformance))
    func registersAndPersistsAccount() async throws {
        let expectedAccount = try referenceAccount()
        let store = PasskeyAccountStoreMock(expecting: [.save(expectedAccount)])
        let registrar = PasskeyRegistrar(
            authenticator: PasskeyAuthenticatorStub(),
            store: store,
            randomGenerator: RandomDataGeneratorStub()
        )

        let account = try await registrar.register(userName: "alice")

        #expect(account == expectedAccount)
        #expect(account.address.description == vectors.publicKey.suiAddress)
        #expect(await store.isSatisfied)
    }

    @Test("Forwards the generated challenge and user handle to the authenticator")
    func forwardsCeremonyParameters() async throws {
        let spy = PasskeyAuthenticatorSpy()
        let registrar = PasskeyRegistrar(
            authenticator: spy,
            store: InMemoryPasskeyAccountStore(),
            randomGenerator: RandomDataGeneratorStub()
        )

        _ = try await registrar.register(userName: "alice")

        let expectedRequest = PasskeyRegistrationRequest(
            challenge: vectors.registration.challenge,
            userID: RandomDataGeneratorStub().randomData(count: 16),
            userName: "alice"
        )
        #expect(await spy.registrationRequests == [expectedRequest])
    }

    @Test("Makes the account readable from the store")
    func makesAccountReadableFromStore() async throws {
        let store = InMemoryPasskeyAccountStore()
        let registrar = PasskeyRegistrar(
            authenticator: PasskeyAuthenticatorStub(),
            store: store,
            randomGenerator: RandomDataGeneratorStub()
        )

        let account = try await registrar.register(userName: "alice")

        #expect(await store.accounts() == [account])
    }

    @Test("Leaves the store untouched when the ceremony fails")
    func leavesStoreUntouchedOnFailure() async {
        let store = PasskeyAccountStoreMock()
        let registrar = PasskeyRegistrar(
            authenticator: PasskeyAuthenticatorStub(registration: .failure(PasskeyAuthorizationError.cancelled)),
            store: store,
            randomGenerator: RandomDataGeneratorStub()
        )

        await #expect(throws: PasskeyAuthorizationError.cancelled) {
            try await registrar.register(userName: "alice")
        }
        #expect(await store.isSatisfied)
    }

    @Test("Never persists an account that fails verification", .tags(.security))
    func neverPersistsUnverifiedAccount() async {
        let store = PasskeyAccountStoreMock()
        let registrar = PasskeyRegistrar(
            authenticator: PasskeyAuthenticatorStub(relyingPartyID: "attacker.example"),
            store: store,
            randomGenerator: RandomDataGeneratorStub()
        )

        await #expect(throws: PasskeyError.relyingPartyMismatch) {
            try await registrar.register(userName: "alice")
        }
        #expect(await store.isSatisfied)
    }

    @Test("Issues a fresh challenge, so a replayed registration is rejected", .tags(.security))
    func rejectsReplayedRegistration() async {
        let store = PasskeyAccountStoreMock()
        let registrar = PasskeyRegistrar(authenticator: PasskeyAuthenticatorStub(), store: store)

        await #expect(throws: PasskeyError.challengeMismatch) {
            try await registrar.register(userName: "alice")
        }
        #expect(await store.isSatisfied)
    }

    @Test("Hands back the created account when saving it fails")
    func reportsCreatedAccountWhenSaveFails() async throws {
        let failure = KeychainError.unexpectedStatus(-25_299)
        let expectedAccount = try referenceAccount()
        let store = PasskeyAccountStoreMock(expecting: [.save(expectedAccount)], failingWith: failure)
        let registrar = PasskeyRegistrar(
            authenticator: PasskeyAuthenticatorStub(),
            store: store,
            randomGenerator: RandomDataGeneratorStub()
        )

        let error = await #expect(throws: PasskeyPersistenceError.self) {
            try await registrar.register(userName: "alice")
        }
        #expect(error?.account == expectedAccount)
        #expect(error?.underlyingError as? KeychainError == failure)
        #expect(await store.isSatisfied)
    }

    private func referenceAccount() throws -> PasskeyAccount {
        PasskeyAccount(
            credentialID: vectors.credentialID,
            publicKey: try PasskeyPublicKey(compressedRepresentation: vectors.publicKey.compressed),
            relyingPartyID: vectors.relyingPartyID,
            userName: "alice"
        )
    }
}
