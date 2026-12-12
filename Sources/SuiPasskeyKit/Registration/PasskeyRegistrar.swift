import Foundation

/// Creates passkey-controlled Sui accounts and records them in an account store.
public struct PasskeyRegistrar: Sendable {
    private static let challengeLength = 32
    private static let userIDLength = 16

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

    /// Registers a new passkey, verifies the ceremony and persists the resulting account.
    ///
    /// - Throws: An error of the authenticator or of ``PasskeyRegistrationVerifier`` when no account was created,
    ///   or ``PasskeyPersistenceError`` carrying the created account when only saving it failed.
    public func register(userName: String) async throws -> PasskeyAccount {
        let relyingPartyID = authenticator.relyingPartyID
        let challenge = randomGenerator.randomData(count: Self.challengeLength)
        let userID = randomGenerator.randomData(count: Self.userIDLength)

        let registration = try await authenticator.register(challenge: challenge, userID: userID, userName: userName)
        let publicKey = try PasskeyRegistrationVerifier(relyingPartyID: relyingPartyID)
            .verify(registration, challenge: challenge)

        let account = PasskeyAccount(
            credentialID: registration.credentialID,
            publicKey: publicKey,
            relyingPartyID: relyingPartyID,
            userName: userName
        )
        do {
            try await store.save(account)
        } catch {
            throw PasskeyPersistenceError(account: account, underlyingError: error)
        }
        return account
    }
}
