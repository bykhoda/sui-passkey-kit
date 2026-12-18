import SwiftUI

struct WalletAccountSection: View {
    let viewModel: WalletViewModel

    var body: some View {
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
            Button("Copy address", action: copyAddress)
            if let accountURL = viewModel.accountURL {
                Link("View on Suiscan", destination: accountURL)
            }
        }
    }

    private func copyAddress() {
        UIPasteboard.general.string = viewModel.account.address.description
    }
}
