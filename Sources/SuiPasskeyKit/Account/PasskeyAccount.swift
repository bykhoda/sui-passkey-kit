import Foundation

/// A Sui account controlled by a passkey.
public struct PasskeyAccount: Codable, Hashable, Identifiable, Sendable {
    /// The ID of the passkey credential, used to request assertions from it.
    public let credentialID: Data
    /// The public key returned when the passkey was registered.
    public let publicKey: PasskeyPublicKey
    /// The domain the passkey is bound to.
    public let relyingPartyID: String
    /// The name shown for the passkey in the system UI.
    public let userName: String

    public init(credentialID: Data, publicKey: PasskeyPublicKey, relyingPartyID: String, userName: String) {
        self.credentialID = credentialID
        self.publicKey = publicKey
        self.relyingPartyID = relyingPartyID
        self.userName = userName
    }

    public var id: Data {
        credentialID
    }

    /// The Sui address controlled by the passkey.
    public var address: SuiAddress {
        publicKey.suiAddress
    }
}
