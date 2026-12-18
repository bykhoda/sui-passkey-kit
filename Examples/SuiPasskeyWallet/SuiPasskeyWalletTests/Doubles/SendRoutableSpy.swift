@testable import SuiPasskeyWallet

@MainActor
final class SendRoutableSpy: SendRoutable {
    private(set) var didSendCount = 0
    private(set) var closeSendCount = 0

    func didSend() {
        didSendCount += 1
    }

    func closeSend() {
        closeSendCount += 1
    }
}
