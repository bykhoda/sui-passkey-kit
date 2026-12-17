import SuiPasskeyKit

@MainActor
protocol OnboardingRoutable: AnyObject {
    func openWallet(for account: PasskeyAccount)
}
