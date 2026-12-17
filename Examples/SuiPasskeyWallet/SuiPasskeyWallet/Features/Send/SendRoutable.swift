@MainActor
protocol SendRoutable: AnyObject {
    func didSend() async
    func closeSend()
}
