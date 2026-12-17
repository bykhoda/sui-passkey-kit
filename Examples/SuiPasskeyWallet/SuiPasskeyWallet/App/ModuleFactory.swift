import SuiPasskeyKit

@MainActor
protocol ModuleFactory {
    func makeOnboardingViewModel(coordinator: any OnboardingRoutable) -> OnboardingViewModel
    func makeWalletViewModel(account: PasskeyAccount, coordinator: any WalletRoutable) -> WalletViewModel
    func makeSendViewModel(account: PasskeyAccount, coordinator: any SendRoutable) -> SendViewModel
}
