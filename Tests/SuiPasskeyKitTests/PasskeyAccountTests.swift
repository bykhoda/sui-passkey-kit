import Foundation
import SuiPasskeyKit
import SuiPasskeyTestSupport
import Testing

@Suite("Passkey account")
struct PasskeyAccountTests {
    private let vectors = ConformanceVectors.shared

    @Test("Is identified by its credential and controls the reference address", .tags(.conformance))
    func identityAndAddress() throws {
        let account = try makeAccount()

        #expect(account.id == vectors.credentialID)
        #expect(account.address.description == vectors.publicKey.suiAddress)
    }

    @Test("Round-trips through Codable")
    func roundTripsThroughCodable() throws {
        let account = try makeAccount()

        let decoded = try JSONDecoder().decode(PasskeyAccount.self, from: JSONEncoder().encode(account))

        #expect(decoded == account)
    }

    private func makeAccount() throws -> PasskeyAccount {
        PasskeyAccount(
            credentialID: vectors.credentialID,
            publicKey: try PasskeyPublicKey(compressedRepresentation: vectors.publicKey.compressed),
            relyingPartyID: vectors.relyingPartyID,
            userName: "alice"
        )
    }
}
