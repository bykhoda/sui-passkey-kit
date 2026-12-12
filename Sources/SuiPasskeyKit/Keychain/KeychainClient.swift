import Foundation

/// Stores generic password items for one service.
protocol KeychainClient: Sendable {
    /// Returns every item of `service`, oldest first and by account name for items created at the same time.
    func items(service: String) throws(KeychainError) -> [KeychainItem]
    func write(_ data: Data, service: String, account: String) throws(KeychainError)
    func delete(service: String, account: String) throws(KeychainError)
    func deleteAll(service: String) throws(KeychainError)
}
