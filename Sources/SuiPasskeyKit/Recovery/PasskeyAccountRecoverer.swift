import Foundation

/// Restores the account of an existing passkey, such as one synced from another device.
public struct PasskeyAccountRecoverer: Sendable {
    private let authenticator: any PasskeyAuthenticating
    private let store: any PasskeyAccountStore
    private let randomGenerator: any RandomDataGenerating

    public init(authenticator: any PasskeyAuthenticating, store: any PasskeyAccountStore) {
        self.init(authenticator: authenticator, store: store, randomGenerator: SystemRandomDataGenerator())
    }

    init(
        authenticator: any PasskeyAuthenticating,
        store: any PasskeyAccountStore,
        randomGenerator: any RandomDataGenerating
    ) {
        self.authenticator = authenticator
        self.store = store
        self.randomGenerator = randomGenerator
    }

    /// Asks for two assertions of a passkey the user picks, recovers its key, verifies both and saves the account.
    ///
    /// - Parameter userName: The name to show for the account; assertions do not carry it.
    public func recoverAccount(userName: String) async throws -> PasskeyAccount {
        let relyingPartyID = authenticator.relyingPartyID
        let firstChallenge = randomGenerator.makeChallenge()
        let first = try await authenticator.authenticate(challenge: firstChallenge, allowedCredentialIDs: [])
        let secondChallenge = randomGenerator.makeChallenge()
        let second = try await authenticator.authenticate(
            challenge: secondChallenge,
            allowedCredentialIDs: [first.credentialID]
        )

        let publicKey = try PasskeyPublicKey(recoveringFrom: first, second)
        let verifier = PasskeyAssertionVerifier(relyingPartyID: relyingPartyID)
        _ = try verifier.verify(first, challenge: firstChallenge, publicKey: publicKey)
        _ = try verifier.verify(second, challenge: secondChallenge, publicKey: publicKey)

        let account = PasskeyAccount(
            credentialID: first.credentialID,
            publicKey: publicKey,
            relyingPartyID: relyingPartyID,
            userName: userName
        )
        try await store.persist(account)
        return account
    }
}
