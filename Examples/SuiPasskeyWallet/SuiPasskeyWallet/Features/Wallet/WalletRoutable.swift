import SuiPasskeyKit

@MainActor
protocol WalletRoutable: AnyObject {
    func openSend(hybridAccount: HybridAccount?)
    func openUpgrade()
    func closeWallet()
}
