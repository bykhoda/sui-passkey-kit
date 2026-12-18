@MainActor
protocol UpgradeRoutable: AnyObject {
    func didUpgrade() async
    func didFailUpgrade() async
    func closeUpgrade()
}
