import Foundation

/// Validates a registration ceremony and extracts the new credential's public key.
public struct PasskeyRegistrationVerifier: Sendable {
    /// The domain the passkey must be bound to.
    public let relyingPartyID: String

    public init(relyingPartyID: String) {
        self.relyingPartyID = relyingPartyID
    }

    /// Checks the client data, the relying party, user presence and verification and the credential of `registration`.
    ///
    /// The attestation statement is not verified.
    ///
    /// - Parameters:
    ///   - registration: The result of the registration ceremony.
    ///   - challenge: The challenge issued for the ceremony.
    /// - Returns: The public key of the new credential.
    public func verify(_ registration: PasskeyRegistration, challenge: Data) throws(PasskeyError) -> PasskeyPublicKey {
        let clientData = try CollectedClientData(json: registration.clientDataJSON)
        try clientData.validate(ceremony: .registration, expectedChallenge: challenge)

        let attestation = try AttestationObject(rawValue: registration.attestationObject)
        try attestation.authenticatorData.validate(relyingPartyID: relyingPartyID)

        guard let credential = attestation.authenticatorData.attestedCredentialData else {
            throw .missingAttestedCredentialData
        }
        guard credential.credentialID == registration.credentialID else {
            throw .credentialMismatch
        }
        return try PasskeyPublicKey(coseKey: credential.publicKey)
    }
}
