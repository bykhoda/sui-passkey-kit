import SuiPasskeyKit
@testable import SuiPasskeyWallet

actor InMemoryHybridAccountStore: HybridAccountStoring {
    private var hybridAccounts: [SuiAddress: HybridAccount]

    init(hybridAccounts: [SuiAddress: HybridAccount] = [:]) {
        self.hybridAccounts = hybridAccounts
    }

    func hybridAccount(for address: SuiAddress) -> HybridAccount? {
        hybridAccounts[address]
    }

    func save(_ hybridAccount: HybridAccount, for address: SuiAddress) {
        hybridAccounts[address] = hybridAccount
    }
}
