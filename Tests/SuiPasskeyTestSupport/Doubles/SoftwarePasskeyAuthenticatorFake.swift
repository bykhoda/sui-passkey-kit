import CryptoKit
import Foundation
import SuiFoundation
import SuiPasskeyKit

public actor SoftwarePasskeyAuthenticatorFake: PasskeyAuthenticating {
    nonisolated public let relyingPartyID: String
    nonisolated public let credentialID: Data
    nonisolated public let publicKey: PasskeyPublicKey

    public private(set) var authenticationRequests: [PasskeyAuthenticationRequest] = []

    private static let signatureCounter: [UInt8] = [0, 0, 0, 0]

    private let privateKey = P256.Signing.PrivateKey()
    private let flags: UInt8

    public init(
        relyingPartyID: String = ConformanceVectors.shared.relyingPartyID,
        credentialID: Data = ConformanceVectors.shared.credentialID,
        isUserVerified: Bool = true
    ) throws {
        self.relyingPartyID = relyingPartyID
        self.credentialID = credentialID
        publicKey = try PasskeyPublicKey(compressedRepresentation: privateKey.publicKey.compressedRepresentation)
        flags = isUserVerified ? 0x05 : 0x01
    }

    nonisolated public func account(userName: String) -> PasskeyAccount {
        PasskeyAccount(credentialID: credentialID, publicKey: publicKey, relyingPartyID: relyingPartyID, userName: userName)
    }

    public func register(challenge: Data, userID: Data, userName: String) throws -> PasskeyRegistration {
        throw PasskeyError.unexpectedCeremony("webauthn.create")
    }

    public func authenticate(challenge: Data, allowedCredentialIDs: [Data]) throws -> PasskeyAssertion {
        authenticationRequests.append(
            PasskeyAuthenticationRequest(challenge: challenge, allowedCredentialIDs: allowedCredentialIDs)
        )
        guard allowedCredentialIDs.isEmpty || allowedCredentialIDs.contains(credentialID) else {
            throw PasskeyAuthorizationError.cancelled
        }
        let authenticatorData = Data(SHA256.hash(data: Data(relyingPartyID.utf8))) + Data([flags] + Self.signatureCounter)
        let clientDataJSON = Data(
            """
            {"type":"webauthn.get","challenge":"\(challenge.base64URLEncodedString())","origin":"https://\(relyingPartyID)"}
            """.utf8
        )
        let signedMessage = authenticatorData + Data(SHA256.hash(data: clientDataJSON))
        return PasskeyAssertion(
            credentialID: credentialID,
            authenticatorData: authenticatorData,
            clientDataJSON: clientDataJSON,
            signature: try privateKey.signature(for: signedMessage).derRepresentation
        )
    }
}
