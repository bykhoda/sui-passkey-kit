import Foundation
import Security
import SuiPasskeyKit

struct KeychainHybridAccountStore: HybridAccountStoring {
    enum Failure: Error, Equatable {
        case status(OSStatus)
        case unexpectedItem
    }

    static let defaultService = "io.github.bykhoda.SuiPasskeyWallet.hybrid-accounts"

    private let service: String

    init(service: String = KeychainHybridAccountStore.defaultService) {
        self.service = service
    }

    func hybridAccount(for address: SuiAddress) throws -> HybridAccount? {
        var query = itemQuery(address: address)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound {
            return nil
        }
        try check(status)
        guard
            let data = result as? Data,
            let hybridAccount = try? JSONDecoder().decode(HybridAccount.self, from: data)
        else {
            throw Failure.unexpectedItem
        }
        return hybridAccount
    }

    func save(_ hybridAccount: HybridAccount, for address: SuiAddress) throws {
        var query = itemQuery(address: address)
        query[kSecValueData as String] = try JSONEncoder().encode(hybridAccount)
        query[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        try check(SecItemAdd(query as CFDictionary, nil))
    }

    private func itemQuery(address: SuiAddress) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: address.description,
        ]
    }

    private func check(_ status: OSStatus) throws {
        guard status == errSecSuccess else {
            throw Failure.status(status)
        }
    }
}

extension KeychainHybridAccountStore.Failure: LocalizedError {
    var errorDescription: String? {
        switch self {
        case let .status(status):
            "The Keychain refused to read or save the hybrid account (OSStatus \(status))."
        case .unexpectedItem:
            "The Keychain holds a hybrid account record this app cannot read."
        }
    }
}
