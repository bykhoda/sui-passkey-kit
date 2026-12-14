import Foundation
import Security

/// Keeps software keys in the app's Keychain, readable only while the device is unlocked and never synced.
struct KeychainSoftwareKeyStore: SoftwareKeyStoring {
    enum Failure: Error, Equatable {
        case status(OSStatus)
        /// The Keychain returned an item this store did not write.
        case unexpectedItem
    }

    static let defaultService = "io.github.bykhoda.SuiPasskeyWallet.software-keys"

    private let service: String

    init(service: String = KeychainSoftwareKeyStore.defaultService) {
        self.service = service
    }

    func save(_ privateKey: Data, credentialID: Data) throws {
        var query = itemQuery(credentialID: credentialID)
        query[kSecValueData as String] = privateKey
        query[kSecAttrGeneric as String] = withUnsafeBytes(of: Date().timeIntervalSince1970.bitPattern.bigEndian) { Data($0) }
        query[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        try check(SecItemAdd(query as CFDictionary, nil))
    }

    func privateKey(credentialID: Data) throws -> Data? {
        var query = itemQuery(credentialID: credentialID)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound {
            return nil
        }
        try check(status)
        guard let privateKey = result as? Data else {
            throw Failure.unexpectedItem
        }
        return privateKey
    }

    func credentialIDs() throws -> [Data] {
        var query = serviceQuery
        query[kSecReturnAttributes as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitAll
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound {
            return []
        }
        try check(status)
        guard let items = result as? [[String: Any]] else {
            throw Failure.unexpectedItem
        }
        return try items
            .map(savedCredential)
            .sorted { $0.savedAt < $1.savedAt }
            .map(\.credentialID)
    }

    private var serviceQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
        ]
    }

    private func itemQuery(credentialID: Data) -> [String: Any] {
        var query = serviceQuery
        query[kSecAttrAccount as String] = credentialID.base64EncodedString()
        return query
    }

    /// Keychain creation dates have a resolution of one second, so the save time is kept in the generic attribute.
    private func savedCredential(_ item: [String: Any]) throws -> (credentialID: Data, savedAt: Double) {
        guard
            let account = item[kSecAttrAccount as String] as? String,
            let credentialID = Data(base64Encoded: account),
            let savedAt = item[kSecAttrGeneric as String] as? Data,
            savedAt.count == MemoryLayout<UInt64>.size
        else {
            throw Failure.unexpectedItem
        }
        return (credentialID, Double(bitPattern: savedAt.reduce(0) { $0 << 8 | UInt64($1) }))
    }

    private func check(_ status: OSStatus) throws {
        guard status == errSecSuccess else {
            throw Failure.status(status)
        }
    }
}
