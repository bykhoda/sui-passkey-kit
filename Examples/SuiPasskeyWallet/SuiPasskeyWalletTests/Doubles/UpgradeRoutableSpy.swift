@testable import SuiPasskeyWallet

@MainActor
final class UpgradeRoutableSpy: UpgradeRoutable {
    private(set) var didUpgradeCount = 0
    private(set) var didFailUpgradeCount = 0
    private(set) var closeUpgradeCount = 0

    func didUpgrade() {
        didUpgradeCount += 1
    }

    func didFailUpgrade() {
        didFailUpgradeCount += 1
    }

    func closeUpgrade() {
        closeUpgradeCount += 1
    }
}
