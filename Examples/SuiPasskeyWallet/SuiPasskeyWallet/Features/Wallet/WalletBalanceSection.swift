import SwiftUI

struct WalletBalanceSection: View {
    let viewModel: WalletViewModel

    var body: some View {
        Section("Devnet") {
            LabeledContent("Balance") {
                if let balance = viewModel.balance {
                    Text(balance.formatted)
                } else {
                    ProgressView()
                }
            }
            Button(action: requestSUI) {
                if viewModel.isFunding {
                    ProgressView()
                } else {
                    Text("Get SUI from the faucet")
                }
            }
            .disabled(viewModel.isFunding)
            Button("Send SUI", action: viewModel.openSend)
                .disabled(!viewModel.canSend)
        }
    }

    private func requestSUI() {
        Task { await viewModel.requestSUI() }
    }
}
