import Foundation
import SuiPasskeyKit
import SuiPasskeyTestSupport
import Testing

@Suite("Passkey signer")
struct PasskeySignerTests {
    private let vectors = ConformanceVectors.shared

    @Test("Produces the reference signature", .tags(.conformance), arguments: ConformanceVectors.shared.signing)
    func producesReferenceSignature(vector: SigningVector) async throws {
        let authenticator = PasskeyAuthenticatorStub(assertion: .success(vector.makeAssertion()))
        let signer = PasskeySigner(account: try account(), authenticator: authenticator)

        let signature = try await signer.sign(vector.makeIntentMessage())

        #expect(signature.base64EncodedString() == vector.serializedSignature)
        #expect(signature.isValid(for: vector.makeIntentMessage(), signer: try account().address))
    }

    @Test("Requests the transaction digest for the account credential only")
    func requestsTransactionDigest() async throws {
        let vector = try #require(vectors.signing.first { $0.intentScope == "TransactionData" })
        let spy = PasskeyAuthenticatorSpy(stub: PasskeyAuthenticatorStub(assertion: .success(vector.makeAssertion())))

        _ = try await PasskeySigner(account: account(), authenticator: spy).signTransaction(vector.payload)

        let expectedRequest = PasskeyAuthenticationRequest(challenge: vector.digest, allowedCredentialIDs: [vectors.credentialID])
        #expect(await spy.authenticationRequests == [expectedRequest])
    }

    @Test("Requests the personal message digest")
    func requestsPersonalMessageDigest() async throws {
        let vector = try #require(vectors.signing.first { $0.intentScope == "PersonalMessage" })
        let spy = PasskeyAuthenticatorSpy(stub: PasskeyAuthenticatorStub(assertion: .success(vector.makeAssertion())))

        _ = try await PasskeySigner(account: account(), authenticator: spy).signPersonalMessage(vector.payload)

        #expect(await spy.authenticationRequests.map(\.challenge) == [vector.digest])
    }

    @Test("Rejects an assertion produced by another credential", .tags(.security))
    func rejectsForeignCredential() async throws {
        let assertion = vectors.signing[0].makeAssertion(credentialID: Data(repeating: 0xEE, count: 16))
        let signer = PasskeySigner(account: try account(), authenticator: PasskeyAuthenticatorStub(assertion: .success(assertion)))

        await #expect(throws: PasskeyError.credentialMismatch) {
            try await signer.signTransaction(vectors.signing[0].payload)
        }
    }

    @Test("Refuses an authenticator bound to another relying party", .tags(.security))
    func refusesForeignRelyingParty() async throws {
        let spy = PasskeyAuthenticatorSpy(stub: PasskeyAuthenticatorStub(relyingPartyID: "attacker.example"))
        let signer = PasskeySigner(account: try account(), authenticator: spy)

        await #expect(throws: PasskeyError.relyingPartyMismatch) {
            try await signer.signTransaction(vectors.signing[0].payload)
        }
        #expect(await spy.authenticationRequests.isEmpty)
    }

    @Test("Never returns a signature for a different payload", .tags(.security))
    func neverSignsDifferentPayload() async throws {
        let signer = PasskeySigner(account: try account(), authenticator: PasskeyAuthenticatorStub())

        await #expect(throws: PasskeyError.challengeMismatch) {
            try await signer.signTransaction(Data("tampered transaction".utf8))
        }
    }

    @Test("Propagates authenticator failures")
    func propagatesAuthenticatorFailures() async throws {
        let authenticator = PasskeyAuthenticatorStub(assertion: .failure(PasskeyAuthorizationError.cancelled))
        let signer = PasskeySigner(account: try account(), authenticator: authenticator)

        await #expect(throws: PasskeyAuthorizationError.cancelled) {
            try await signer.signTransaction(vectors.signing[0].payload)
        }
    }

    private func account() throws -> PasskeyAccount {
        PasskeyAccount(
            credentialID: vectors.credentialID,
            publicKey: try PasskeyPublicKey(compressedRepresentation: vectors.publicKey.compressed),
            relyingPartyID: vectors.relyingPartyID,
            userName: "danila"
        )
    }
}
