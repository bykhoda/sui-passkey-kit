import SuiPasskeyKit

@MainActor
protocol ModuleFactory {
    func makeOnboardingViewModel(coordinator: any OnboardingRoutable) -> OnboardingViewModel
    func makeWalletViewModel(account: PasskeyAccount, coordinator: any WalletRoutable) -> WalletViewModel
    func makeSendViewModel(account: PasskeyAccount, hybridAccount: HybridAccount?, coordinator: any SendRoutable) -> SendViewModel
    @available(iOS 26, *)
    func makeUpgradeViewModel(account: PasskeyAccount, coordinator: any UpgradeRoutable) -> UpgradeViewModel
}
