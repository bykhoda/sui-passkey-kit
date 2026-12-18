import SwiftUI

struct WalletCoordinatorView: View {
    @Bindable var coordinator: WalletCoordinator

    var body: some View {
        if let rootViewModel = coordinator.rootViewModel {
            WalletView(viewModel: rootViewModel)
                .sheet(item: $coordinator.sendViewModel, content: SendView.init)
                .sheet(item: $coordinator.upgradeViewModel, content: UpgradeView.init)
        }
    }
}
