import Foundation
import SuiPasskeyKit

struct FailingAccountStore: PasskeyAccountStore {
    struct Failure: LocalizedError {
        var errorDescription: String? {
            "The account store is unavailable."
        }
    }

    func accounts() throws -> [PasskeyAccount] {
        throw Failure()
    }

    func save(_ account: PasskeyAccount) throws {
        throw Failure()
    }

    func removeAccount(credentialID: Data) throws {
        throw Failure()
    }
}
