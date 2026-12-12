import Foundation

/// A Sui account controlled by a passkey.
public struct PasskeyAccount: Codable, Hashable, Identifiable, Sendable {
    public let credentialID: Data
    public let publicKey: PasskeyPublicKey
    public let relyingPartyID: String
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

    public var address: SuiAddress {
        publicKey.suiAddress
    }
}
