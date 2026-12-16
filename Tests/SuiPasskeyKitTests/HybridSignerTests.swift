#if compiler(>=6.2)
import Foundation
import SuiPasskeyKit
import SuiPasskeyTestSupport
import Testing

@Suite("Hybrid signer")
struct HybridSignerTests {
    private static let transaction = Data("transaction bytes".utf8)

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Signs with any two keys of the account", arguments: HybridAccountFixture.Pair.allCases)
    func signsWithTwoKeys(pair: HybridAccountFixture.Pair) async throws {
        let keys = try HybridAccountFixture()
        let signer = try HybridSigner(account: keys.account, members: keys.members(pair))

        let signature = try await signer.signTransaction(Self.transaction)

        #expect(signature.signatures.count == 2)
        #expect(signature.publicKey == keys.account.committee)
        #expect(signature.isValid(for: .transaction(Self.transaction), signer: keys.account.address))
        #expect(!signature.isValid(for: .personalMessage(Self.transaction), signer: keys.account.address))
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Asks the passkey to sign the intent digest once")
    func asksPasskeyOnce() async throws {
        let keys = try HybridAccountFixture()
        let signer = try HybridSigner(account: keys.account, members: keys.members(.passkeyAndDevice))

        let signature = try await signer.signPersonalMessage(Self.transaction)

        let requests = await keys.authenticator.authenticationRequests
        #expect(requests.map(\.challenge) == [IntentMessage.personalMessage(Self.transaction).digest])
        #expect(signature.isValid(for: .personalMessage(Self.transaction), signer: keys.account.address))
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Refuses members that cannot sign for the account", .tags(.security))
    func refusesInvalidMembers() async throws {
        let keys = try HybridAccountFixture()
        let outsider = try SoftwareMLDSA65Signer()
        let otherPasskey = HybridAccountFixture.passkeySigner(try SoftwarePasskeyAuthenticatorFake())

        #expect(throws: PasskeyError.signerMismatch) {
            try HybridSigner(account: keys.account, members: [.passkey(keys.passkey), .mldsa65(outsider)])
        }
        #expect(throws: PasskeyError.signerMismatch) {
            try HybridSigner(account: keys.account, members: [.passkey(otherPasskey), .mldsa65(keys.device)])
        }
        #expect(throws: PasskeyError.malformedMultiSigSignature) {
            try HybridSigner(account: keys.account, members: [.mldsa65(keys.device), .mldsa65(keys.device)])
        }
        #expect(throws: PasskeyError.insufficientSignatureWeight) {
            try HybridSigner(account: keys.account, members: [.passkey(keys.passkey)])
        }
        #expect(await keys.authenticator.authenticationRequests.isEmpty)
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Refuses a passkey whose authenticator serves another relying party before any key signs", .tags(.security))
    func refusesPasskeyOfAnotherRelyingParty() async throws {
        let keys = try HybridAccountFixture()
        let account = PasskeyAccount(
            credentialID: keys.authenticator.credentialID,
            publicKey: keys.authenticator.publicKey,
            relyingPartyID: "other.example",
            userName: "alice"
        )
        let passkey = PasskeySigner(account: account, authenticator: keys.authenticator)

        #expect(throws: PasskeyError.relyingPartyMismatch) {
            try HybridSigner(account: keys.account, members: [.mldsa65(keys.device), .passkey(passkey)])
        }
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Stops at the first member that fails without asking the rest")
    func stopsAtFailingMember() async throws {
        let authenticator = try SoftwarePasskeyAuthenticatorFake()
        let device = try MLDSA65SignerStub(output: .failure)
        let passkey = HybridAccountFixture.passkeySigner(authenticator)
        let account = try HybridAccount(passkeyPublicKey: authenticator.publicKey, devicePublicKey: device.publicKey)
        let signer = try HybridSigner(account: account, members: [.mldsa65(device), .passkey(passkey)])

        await #expect(throws: MLDSA65SignerStub.Failure()) {
            try await signer.signTransaction(Self.transaction)
        }
        #expect(await authenticator.authenticationRequests.isEmpty)
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Never returns a signature with an invalid member signature", .tags(.security))
    func refusesInvalidMemberSignature() async throws {
        let authenticator = try SoftwarePasskeyAuthenticatorFake()
        let device = try MLDSA65SignerStub(output: .tampered)
        let passkey = HybridAccountFixture.passkeySigner(authenticator)
        let account = try HybridAccount(passkeyPublicKey: authenticator.publicKey, devicePublicKey: device.publicKey)
        let signer = try HybridSigner(account: account, members: [.passkey(passkey), .mldsa65(device)])

        await #expect(throws: PasskeyError.invalidSignature) {
            try await signer.signTransaction(Self.transaction)
        }
    }
}
#endif
