import Observation
import SuiPasskeyKit

@MainActor
@Observable
final class AppCoordinator {
    enum ViewState {
        case loading
        case onboarding(OnboardingViewModel)
        case wallet(WalletCoordinator)
    }

    var errorMessage: String?

    private(set) var viewState = ViewState.loading

    private let startupProcessor: StartupProcessor
    private let factory: any ModuleFactory

    init(startupProcessor: StartupProcessor, factory: any ModuleFactory) {
        self.startupProcessor = startupProcessor
        self.factory = factory
    }

    func start() async {
        do {
            if let account = try await startupProcessor.signedInAccount() {
                openWallet(for: account)
            } else {
                openOnboarding()
            }
        } catch {
            errorMessage = ErrorMessage.text(for: error)
            openOnboarding()
        }
    }

    private func openOnboarding() {
        viewState = .onboarding(factory.makeOnboardingViewModel(coordinator: self))
    }
}

extension AppCoordinator: OnboardingRoutable {
    func openWallet(for account: PasskeyAccount) {
        let coordinator = WalletCoordinator(account: account, factory: factory) { [weak self] in
            self?.openOnboarding()
        }
        coordinator.start()
        viewState = .wallet(coordinator)
    }
}
