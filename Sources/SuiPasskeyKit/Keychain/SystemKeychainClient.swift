import Foundation
import Security

/// Generic password storage in the data protection keychain.
///
/// Synchronizable items follow the user's passkeys through iCloud Keychain; others never leave the device.
/// Items that require an unlocked device cannot be read while it is locked.
struct SystemKeychainClient: KeychainClient {
    private let accessGroup: String?
    private let isSynchronizable: Bool
    private let requiresUnlockedDevice: Bool
    private let services: any KeychainServices

    init(
        accessGroup: String?,
        isSynchronizable: Bool,
        requiresUnlockedDevice: Bool = false,
        services: any KeychainServices = SystemKeychainServices()
    ) {
        self.accessGroup = accessGroup
        self.isSynchronizable = isSynchronizable
        self.requiresUnlockedDevice = requiresUnlockedDevice
        self.services = services
    }

    func items(service: String) throws(KeychainError) -> [KeychainItem] {
        var query = baseQuery(service: service)
        query[kSecMatchLimit as String] = kSecMatchLimitAll
        query[kSecReturnAttributes as String] = true
        query[kSecReturnData as String] = true

        let (status, result) = services.copyMatching(query)
        switch status {
        case errSecSuccess:
            guard let attributeSets = result as? [[String: Any]] else {
                throw .unexpectedItemData
            }
            return try attributeSets
                .map(Self.datedItem)
                .sorted { ($0.creationDate, $0.item.account) < ($1.creationDate, $1.item.account) }
                .map(\.item)
        case errSecItemNotFound:
            return []
        default:
            throw .unexpectedStatus(status)
        }
    }

    func item(service: String, account: String) throws(KeychainError) -> Data? {
        var query = itemQuery(service: service, account: account)
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        query[kSecReturnData as String] = true

        let (status, result) = services.copyMatching(query)
        switch status {
        case errSecSuccess:
            guard let data = result as? Data else {
                throw .unexpectedItemData
            }
            return data
        case errSecItemNotFound:
            return nil
        default:
            throw .unexpectedStatus(status)
        }
    }

    func write(_ data: Data, service: String, account: String) throws(KeychainError) {
        let query = itemQuery(service: service, account: account)
        let status = services.update(query, with: [kSecValueData as String: data])
        switch status {
        case errSecSuccess:
            return
        case errSecItemNotFound:
            try add(data, query: query)
        default:
            throw .unexpectedStatus(status)
        }
    }

    func delete(service: String, account: String) throws(KeychainError) {
        try delete(matching: itemQuery(service: service, account: account))
    }

    func deleteAll(service: String) throws(KeychainError) {
        try delete(matching: baseQuery(service: service))
    }

    private func add(_ data: Data, query: [String: Any]) throws(KeychainError) {
        var attributes = query
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = accessibility

        let status = services.add(attributes)
        switch status {
        case errSecSuccess:
            return
        case errSecDuplicateItem:
            let retryStatus = services.update(query, with: [kSecValueData as String: data])
            guard retryStatus == errSecSuccess else {
                throw .unexpectedStatus(retryStatus)
            }
        default:
            throw .unexpectedStatus(status)
        }
    }

    private var accessibility: CFString {
        switch (isSynchronizable, requiresUnlockedDevice) {
        case (true, false):
            kSecAttrAccessibleAfterFirstUnlock
        case (false, false):
            kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        case (true, true):
            kSecAttrAccessibleWhenUnlocked
        case (false, true):
            kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        }
    }

    private func delete(matching query: [String: Any]) throws(KeychainError) {
        let status = services.delete(query)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw .unexpectedStatus(status)
        }
    }

    private func baseQuery(service: String) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrSynchronizable as String: isSynchronizable,
            kSecUseDataProtectionKeychain as String: true,
        ]
        if let accessGroup {
            query[kSecAttrAccessGroup as String] = accessGroup
        }
        return query
    }

    private func itemQuery(service: String, account: String) -> [String: Any] {
        var query = baseQuery(service: service)
        query[kSecAttrAccount as String] = account
        return query
    }

    private static func datedItem(from attributes: [String: Any]) throws(KeychainError) -> (item: KeychainItem, creationDate: Date) {
        guard
            let account = attributes[kSecAttrAccount as String] as? String,
            let data = attributes[kSecValueData as String] as? Data,
            let creationDate = attributes[kSecAttrCreationDate as String] as? Date
        else {
            throw .unexpectedItemData
        }
        return (KeychainItem(account: account, data: data), creationDate)
    }
}
