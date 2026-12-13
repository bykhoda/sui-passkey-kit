import Foundation
import os
@testable import SuiPasskeyWallet

final class InMemorySoftwareKeyStore: SoftwareKeyStoring {
    private let keys = OSAllocatedUnfairLock<[(credentialID: Data, privateKey: Data)]>(initialState: [])

    func save(_ privateKey: Data, credentialID: Data) {
        keys.withLock { $0.append((credentialID, privateKey)) }
    }

    func privateKey(credentialID: Data) -> Data? {
        keys.withLock { keys in keys.first { $0.credentialID == credentialID }?.privateKey }
    }

    func credentialIDs() -> [Data] {
        keys.withLock { $0.map(\.credentialID) }
    }
}
