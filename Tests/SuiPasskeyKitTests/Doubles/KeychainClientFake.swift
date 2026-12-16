import Foundation
import os
@testable import SuiPasskeyKit

/// An in-memory Keychain that keeps items per service in insertion order and can be told to fail.
final class KeychainClientFake: KeychainClient {
    private struct State {
        var items: [String: [KeychainItem]] = [:]
        var failure: KeychainError?
        var readCount = 0
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    init(items: [String: [KeychainItem]] = [:]) {
        state.withLock { $0.items = items }
    }

    func items(forService service: String) -> [KeychainItem] {
        state.withLock { $0.items[service] ?? [] }
    }

    var readCount: Int {
        state.withLock { $0.readCount }
    }

    func failEveryCall(with failure: KeychainError) {
        state.withLock { $0.failure = failure }
    }

    func items(service: String) throws(KeychainError) -> [KeychainItem] {
        try perform { state in
            state.readCount += 1
            return state.items[service] ?? []
        }
    }

    func item(service: String, account: String) throws(KeychainError) -> Data? {
        try perform { state in
            state.readCount += 1
            return state.items[service]?.first { $0.account == account }?.data
        }
    }

    func write(_ data: Data, service: String, account: String) throws(KeychainError) {
        try perform { state in
            let item = KeychainItem(account: account, data: data)
            if let index = state.items[service]?.firstIndex(where: { $0.account == account }) {
                state.items[service]?[index] = item
            } else {
                state.items[service, default: []].append(item)
            }
        }
    }

    func delete(service: String, account: String) throws(KeychainError) {
        try perform { $0.items[service]?.removeAll { $0.account == account } }
    }

    func deleteAll(service: String) throws(KeychainError) {
        try perform { $0.items[service] = nil }
    }

    private func perform<Result: Sendable>(_ body: @Sendable (inout State) -> Result) throws(KeychainError) -> Result {
        let outcome: Swift.Result<Result, KeychainError> = state.withLock { state in
            if let failure = state.failure {
                return .failure(failure)
            }
            return .success(body(&state))
        }
        return try outcome.get()
    }
}
