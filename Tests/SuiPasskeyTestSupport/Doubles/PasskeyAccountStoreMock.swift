import Foundation
import SuiPasskeyKit

/// Verifies that the store receives exactly the expected calls, in order.
public actor PasskeyAccountStoreMock: PasskeyAccountStore {
    private let expectedCalls: [PasskeyAccountStoreCall]
    private let failure: (any Error)?
    private var receivedCalls: [PasskeyAccountStoreCall] = []

    public init(expecting expectedCalls: [PasskeyAccountStoreCall] = [], failingWith failure: (any Error)? = nil) {
        self.expectedCalls = expectedCalls
        self.failure = failure
    }

    public var isSatisfied: Bool {
        receivedCalls == expectedCalls
    }

    public func accounts() throws -> [PasskeyAccount] {
        try record(.accounts)
        return []
    }

    public func save(_ account: PasskeyAccount) throws {
        try record(.save(account))
    }

    public func removeAccount(credentialID: Data) throws {
        try record(.removeAccount(credentialID))
    }

    private func record(_ call: PasskeyAccountStoreCall) throws {
        receivedCalls.append(call)
        if let failure {
            throw failure
        }
    }
}
