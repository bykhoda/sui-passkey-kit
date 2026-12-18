import SwiftUI

struct WalletView: View {
    @Bindable var viewModel: WalletViewModel

    var body: some View {
        NavigationStack {
            List {
                WalletAccountSection(viewModel: viewModel)
                WalletBalanceSection(viewModel: viewModel)
                WalletSecuritySection(viewModel: viewModel)
                if viewModel.usesSoftwareAuthenticator {
                    SoftwareAuthenticatorNotice()
                }
                Section {
                    Button("Forget account on this device", role: .destructive, action: forget)
                } footer: {
                    Text("The key stays with the authenticator, so Recover account brings the account back.")
                }
            }
            .navigationTitle("Wallet")
            .task { await viewModel.refresh() }
            .refreshable { await viewModel.refresh() }
            .errorAlert($viewModel.errorMessage)
        }
    }

    private func forget() {
        Task { await viewModel.forget() }
    }
}
