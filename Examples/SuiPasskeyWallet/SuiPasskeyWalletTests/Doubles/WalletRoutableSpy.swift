import SuiPasskeyKit
@testable import SuiPasskeyWallet

@MainActor
final class WalletRoutableSpy: WalletRoutable {
    private(set) var sentWith: [HybridAccount?] = []
    private(set) var openUpgradeCount = 0
    private(set) var closeWalletCount = 0

    func openSend(hybridAccount: HybridAccount?) {
        sentWith.append(hybridAccount)
    }

    func openUpgrade() {
        openUpgradeCount += 1
    }

    func closeWallet() {
        closeWalletCount += 1
    }
}
