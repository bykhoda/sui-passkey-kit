import SwiftUI

struct RootView: View {
    let model: AppModel

    var body: some View {
        content
            .errorAlert(
                Binding(
                    get: { model.errorMessage },
                    set: { model.errorMessage = $0 }
                )
            )
    }

    @ViewBuilder
    private var content: some View {
        switch model.state {
        case .loading:
            ProgressView()
                .task { await model.load() }
        case .signedOut:
            OnboardingView(
                viewModel: OnboardingViewModel(dependencies: model.dependencies) { account in
                    model.signIn(account)
                }
            )
        case let .signedIn(account):
            WalletView(
                viewModel: WalletViewModel(account: account, dependencies: model.dependencies) {
                    await model.forget(account)
                }
            )
            .id(account.id)
        }
    }
}
