import SwiftUI

struct WalletUpgradeButton: View {
    let title: LocalizedStringKey
    let viewModel: WalletViewModel

    var body: some View {
        if viewModel.supportsHybridAccounts {
            Button(title, action: viewModel.openUpgrade)
                .disabled(!viewModel.canUpgrade)
        }
    }
}
