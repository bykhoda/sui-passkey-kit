import SwiftUI

struct AppCoordinatorView: View {
    @Bindable var coordinator: AppCoordinator

    var body: some View {
        Group {
            switch coordinator.viewState {
            case .loading:
                ProgressView()
                    .task { await coordinator.start() }
            case let .onboarding(viewModel):
                OnboardingView(viewModel: viewModel)
            case let .wallet(walletCoordinator):
                WalletCoordinatorView(coordinator: walletCoordinator)
                    .id(ObjectIdentifier(walletCoordinator))
            }
        }
        .errorAlert($coordinator.errorMessage)
    }
}
