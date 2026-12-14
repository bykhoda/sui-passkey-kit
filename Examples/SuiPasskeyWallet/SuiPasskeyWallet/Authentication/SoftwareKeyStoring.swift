import Foundation

/// Stores the private keys of ``SoftwarePasskeyAuthenticator`` by credential ID.
protocol SoftwareKeyStoring: Sendable {
    func save(_ privateKey: Data, credentialID: Data) throws
    func privateKey(credentialID: Data) throws -> Data?
    /// Returns the stored credential IDs, oldest first.
    func credentialIDs() throws -> [Data]
}
