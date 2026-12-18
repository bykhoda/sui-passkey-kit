import SuiPasskeyKit
@testable import SuiPasskeyWallet

actor AccountUpgraderSpy: AccountUpgrading {
    private(set) var upgradedAccounts: [PasskeyAccount] = []

    private let result: Result<AccountUpgradeResult, any Error>

    init(result: Result<AccountUpgradeResult, any Error>) {
        self.result = result
    }

    func upgrade(_ account: PasskeyAccount) throws -> AccountUpgradeResult {
        upgradedAccounts.append(account)
        return try result.get()
    }
}
