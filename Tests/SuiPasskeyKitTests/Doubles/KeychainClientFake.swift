import Foundation
import os
@testable import SuiPasskeyKit

final class KeychainClientFake: KeychainClient {
    private let items: OSAllocatedUnfairLock<[String: Data]>

    init(items: [String: Data] = [:]) {
        self.items = OSAllocatedUnfairLock(initialState: items)
    }

    var storedItemCount: Int {
        items.withLock { $0.count }
    }

    func read(service: String, account: String) throws -> Data? {
        items.withLock { $0[Self.key(service: service, account: account)] }
    }

    func write(_ data: Data, service: String, account: String) throws {
        items.withLock { $0[Self.key(service: service, account: account)] = data }
    }

    func delete(service: String, account: String) throws {
        _ = items.withLock { $0.removeValue(forKey: Self.key(service: service, account: account)) }
    }

    static func key(service: String, account: String) -> String {
        "\(service)/\(account)"
    }
}
