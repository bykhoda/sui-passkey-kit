import Foundation

/// The versioned storage record of a ``PasskeyAccount``, kept apart from the public model so it can evolve.
///
/// The credential ID is the Keychain item's account attribute and is not repeated here.
struct StoredPasskeyAccount: Codable, Equatable, Sendable {
    static let currentVersion = 1

    let version: Int
    let publicKey: Data
    let relyingPartyID: String
    let userName: String

    init(_ account: PasskeyAccount) {
        version = Self.currentVersion
        publicKey = account.publicKey.compressedRepresentation
        relyingPartyID = account.relyingPartyID
        userName = account.userName
    }

    func account(credentialID: Data) throws -> PasskeyAccount {
        guard version == Self.currentVersion else {
            throw PasskeyAccountStoreError.corruptedAccount(credentialID: credentialID)
        }
        return PasskeyAccount(
            credentialID: credentialID,
            publicKey: try PasskeyPublicKey(compressedRepresentation: publicKey),
            relyingPartyID: relyingPartyID,
            userName: userName
        )
    }
}
