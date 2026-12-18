import SuiPasskeyKit

enum AccountSecurity: Equatable, Sendable {
    case passkey
    case upgradeStarted(HybridAccount)
    case hybrid(HybridAccount)
    case otherSigners([SuiAddress])

    init(account: SuiAddress, signers: [SuiAddress], hybridAccount: HybridAccount?) {
        let others = signers.filter { $0 != account && $0 != hybridAccount?.address }
        if !others.isEmpty {
            self = .otherSigners(others)
        } else if let hybridAccount {
            self = signers.contains(account) ? .upgradeStarted(hybridAccount) : .hybrid(hybridAccount)
        } else {
            self = .passkey
        }
    }
}
