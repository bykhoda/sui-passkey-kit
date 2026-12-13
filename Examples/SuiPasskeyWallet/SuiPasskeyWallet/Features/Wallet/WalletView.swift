import SwiftUI
import UIKit

struct WalletView: View {
    @State private var viewModel: WalletViewModel
    @State private var isSendPresented = false

    init(viewModel: WalletViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            List {
                accountSection
                balanceSection
                if viewModel.usesSoftwareAuthenticator {
                    SoftwareAuthenticatorNotice()
                }
                Section {
                    Button("Forget account on this device", role: .destructive) {
                        Task { await viewModel.forget() }
                    }
                } footer: {
                    Text("The key stays with the authenticator, so Recover account brings the account back.")
                }
            }
            .navigationTitle("Wallet")
            .task { await viewModel.refresh() }
            .refreshable { await viewModel.refresh() }
            .sheet(isPresented: $isSendPresented) {
                SendView(viewModel: viewModel.makeSendViewModel())
            }
            .errorAlert($viewModel.errorMessage)
        }
    }

    private var accountSection: some View {
        Section("Account") {
            LabeledContent("Name", value: viewModel.account.userName)
            VStack(alignment: .leading, spacing: 4) {
                Text("Address")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(viewModel.account.address.description)
                    .font(.footnote.monospaced())
                    .textSelection(.enabled)
            }
            Button("Copy address") {
                UIPasteboard.general.string = viewModel.account.address.description
            }
            if let accountURL = viewModel.accountURL {
                Link("View on Suiscan", destination: accountURL)
            }
        }
    }

    private var balanceSection: some View {
        Section("Devnet") {
            LabeledContent("Balance") {
                if let balance = viewModel.balance {
                    Text(balance.formatted)
                } else {
                    ProgressView()
                }
            }
            Button {
                Task { await viewModel.requestSUI() }
            } label: {
                if viewModel.isFunding {
                    ProgressView()
                } else {
                    Text("Get SUI from the faucet")
                }
            }
            .disabled(viewModel.isFunding)
            Button("Send SUI") {
                isSendPresented = true
            }
            .disabled(!viewModel.canSend)
        }
    }
}
