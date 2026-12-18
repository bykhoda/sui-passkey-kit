import Observation
import SuiPasskeyKit

@MainActor
@Observable
final class WalletCoordinator {
    var sendViewModel: SendViewModel?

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
    func openSend() {
        sendViewModel = factory.makeSendViewModel(account: account, coordinator: self)
    }

    func closeWallet() {
        dismissAction()
    }
}

extension WalletCoordinator: SendRoutable {
    func didSend() async {
        await rootViewModel?.refresh()
    }

    func closeSend() {
        sendViewModel = nil
    }
}
