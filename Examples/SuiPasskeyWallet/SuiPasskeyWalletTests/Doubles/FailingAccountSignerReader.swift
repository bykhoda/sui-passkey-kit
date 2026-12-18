import Foundation
import SuiPasskeyKit
@testable import SuiPasskeyWallet

struct FailingAccountSignerReader: AccountSignerReading {
    struct Failure: LocalizedError {
        var errorDescription: String? {
            "The node did not answer."
        }
    }

    func signers(of address: SuiAddress) throws -> [SuiAddress] {
        throw Failure()
    }
}
