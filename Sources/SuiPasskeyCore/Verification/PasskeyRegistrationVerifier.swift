import Foundation

/// Validates a registration ceremony and extracts the new credential's public key.
public struct PasskeyRegistrationVerifier: Sendable {
    public let relyingPartyID: String

    public init(relyingPartyID: String) {
        self.relyingPartyID = relyingPartyID
    }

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
