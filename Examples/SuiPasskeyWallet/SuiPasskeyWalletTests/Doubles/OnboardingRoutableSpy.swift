import SuiPasskeyKit
@testable import SuiPasskeyWallet

@MainActor
final class OnboardingRoutableSpy: OnboardingRoutable {
    private(set) var openedAccounts: [PasskeyAccount] = []

    func openWallet(for account: PasskeyAccount) {
        openedAccounts.append(account)
    }
}
