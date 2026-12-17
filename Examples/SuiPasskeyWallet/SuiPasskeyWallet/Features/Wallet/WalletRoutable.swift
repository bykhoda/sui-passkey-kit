@MainActor
protocol WalletRoutable: AnyObject {
    func openSend()
    func closeWallet()
}
