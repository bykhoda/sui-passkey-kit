import Foundation

/// Signs Sui transactions and personal messages with a passkey account.
public struct PasskeySigner: Sendable {
    /// The account whose passkey signs.
    public let account: PasskeyAccount

    private let authenticator: any PasskeyAuthenticating

    public init(account: PasskeyAccount, authenticator: any PasskeyAuthenticating) {
        self.account = account
        self.authenticator = authenticator
    }

    /// Signs BCS-serialized `TransactionData`.
    public func signTransaction(_ transactionData: Data) async throws -> PasskeySignature {
        try await sign(.transaction(transactionData))
    }

    /// Signs an arbitrary personal message.
    public func signPersonalMessage(_ message: Data) async throws -> PasskeySignature {
        try await sign(.personalMessage(message))
    }

    /// Asks the passkey to sign the intent digest and verifies the result before returning it.
    public func sign(_ message: IntentMessage) async throws -> PasskeySignature {
        try validateRelyingParty()
        let challenge = message.digest
        let assertion = try await authenticator.authenticate(
            challenge: challenge,
            allowedCredentialIDs: [account.credentialID]
        )
        guard assertion.credentialID == account.credentialID else {
            throw PasskeyError.credentialMismatch
        }
        return try PasskeyAssertionVerifier(relyingPartyID: account.relyingPartyID)
            .verify(assertion, challenge: challenge, publicKey: account.publicKey)
    }

    func validateRelyingParty() throws(PasskeyError) {
        guard authenticator.relyingPartyID == account.relyingPartyID else {
            throw .relyingPartyMismatch
        }
    }
}

// MARK: - SuiTransactionSigning

extension PasskeySigner: SuiTransactionSigning {
    var sender: SuiAddress {
        account.address
    }

    func serializedSignature(forTransaction transactionData: Data) async throws -> Data {
        try await signTransaction(transactionData).serializedRepresentation
    }
}
