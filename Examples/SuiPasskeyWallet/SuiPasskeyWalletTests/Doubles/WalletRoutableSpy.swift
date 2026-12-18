@testable import SuiPasskeyWallet

@MainActor
final class WalletRoutableSpy: WalletRoutable {
    private(set) var openSendCount = 0
    private(set) var closeWalletCount = 0

    func openSend() {
        openSendCount += 1
    }

    func closeWallet() {
        closeWalletCount += 1
    }
}
