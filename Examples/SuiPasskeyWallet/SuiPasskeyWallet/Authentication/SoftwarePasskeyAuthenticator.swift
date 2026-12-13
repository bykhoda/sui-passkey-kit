import CryptoKit
import Foundation
import SuiPasskeyKit

/// Performs WebAuthn ceremonies with CryptoKit keys that the app stores itself, so the demo runs on a simulator
/// without an associated domain.
///
/// The keys are not passkeys: they do not sync, and no system sheet asks the user to approve a signature.
actor SoftwarePasskeyAuthenticator: PasskeyAuthenticating {
    private static let credentialIDLength = 16
    private static let userPresent: UInt8 = 0x01
    private static let userVerified: UInt8 = 0x04
    private static let attestedCredentialData: UInt8 = 0x40

    nonisolated let relyingPartyID: String

    private let keyStore: any SoftwareKeyStoring

    init(relyingPartyID: String, keyStore: any SoftwareKeyStoring) {
        self.relyingPartyID = relyingPartyID
        self.keyStore = keyStore
    }

    func register(challenge: Data, userID: Data, userName: String) throws -> PasskeyRegistration {
        let privateKey = P256.Signing.PrivateKey()
        let credentialID = Data((0..<Self.credentialIDLength).map { _ in UInt8.random(in: .min ... .max) })
        try keyStore.save(privateKey.rawRepresentation, credentialID: credentialID)

        let flags = Self.userPresent | Self.userVerified | Self.attestedCredentialData
        let authenticatorData = WebAuthnEncoding.authenticatorData(relyingPartyID: relyingPartyID, flags: flags)
            + WebAuthnEncoding.attestedCredentialData(credentialID: credentialID, publicKey: privateKey.publicKey)
        return PasskeyRegistration(
            credentialID: credentialID,
            attestationObject: WebAuthnEncoding.noneAttestationObject(authenticatorData: authenticatorData),
            clientDataJSON: WebAuthnEncoding.clientDataJSON(
                type: "webauthn.create",
                challenge: challenge,
                relyingPartyID: relyingPartyID
            )
        )
    }

    /// Signs with the newest stored key among `allowedCredentialIDs`, or among all keys when the list is empty.
    ///
    /// - Throws: `PasskeyAuthorizationError.cancelled` when no stored key matches, as the system sheet does.
    func authenticate(challenge: Data, allowedCredentialIDs: [Data]) throws -> PasskeyAssertion {
        let storedIDs = try keyStore.credentialIDs()
        let candidates = allowedCredentialIDs.isEmpty ? storedIDs : storedIDs.filter(allowedCredentialIDs.contains)
        guard let credentialID = candidates.last, let rawKey = try keyStore.privateKey(credentialID: credentialID) else {
            throw PasskeyAuthorizationError.cancelled
        }
        let privateKey = try P256.Signing.PrivateKey(rawRepresentation: rawKey)
        let authenticatorData = WebAuthnEncoding.authenticatorData(
            relyingPartyID: relyingPartyID,
            flags: Self.userPresent | Self.userVerified
        )
        let clientDataJSON = WebAuthnEncoding.clientDataJSON(
            type: "webauthn.get",
            challenge: challenge,
            relyingPartyID: relyingPartyID
        )
        let signature = try privateKey.signature(for: authenticatorData + Data(SHA256.hash(data: clientDataJSON)))
        return PasskeyAssertion(
            credentialID: credentialID,
            authenticatorData: authenticatorData,
            clientDataJSON: clientDataJSON,
            signature: signature.derRepresentation
        )
    }
}
