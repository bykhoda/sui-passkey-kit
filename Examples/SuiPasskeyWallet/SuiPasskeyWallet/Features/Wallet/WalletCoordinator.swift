import Observation
import SuiPasskeyKit

@MainActor
@Observable
final class WalletCoordinator {
    var sendViewModel: SendViewModel?
    var upgradeViewModel: UpgradeViewModel?

    private(set) var rootViewModel: WalletViewModel?

    private let account: PasskeyAccount
    private let factory: any ModuleFactory
    private let dismissAction: @MainActor () -> Void

    init(account: PasskeyAccount, factory: any ModuleFactory, dismissAction: @escaping @MainActor () -> Void) {
        self.account = account
        self.factory = factory
        self.dismissAction = dismissAction
    }

    func start() {
        rootViewModel = factory.makeWalletViewModel(account: account, coordinator: self)
    }
}

extension WalletCoordinator: WalletRoutable {
    func openSend(hybridAccount: HybridAccount?) {
        sendViewModel = factory.makeSendViewModel(account: account, hybridAccount: hybridAccount, coordinator: self)
    }

    func openUpgrade() {
        guard #available(iOS 26, *) else {
            return
        }
        upgradeViewModel = factory.makeUpgradeViewModel(account: account, coordinator: self)
    }

    func closeWallet() {
        dismissAction()
    }
}

extension WalletCoordinator: SendRoutable {
    func didSend() async {
        await rootViewModel?.refreshAfterTransfer()
    }

    func closeSend() {
        sendViewModel = nil
    }
}

extension WalletCoordinator: UpgradeRoutable {
    func didUpgrade() async {
        await rootViewModel?.refreshAfterUpgrade()
    }

    func didFailUpgrade() async {
        await rootViewModel?.refresh()
    }

    func closeUpgrade() {
        upgradeViewModel = nil
    }
}
