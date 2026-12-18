import SwiftUI

struct WalletSecuritySection: View {
    let viewModel: WalletViewModel

    var body: some View {
        Section {
            switch viewModel.security {
            case .passkey:
                LabeledContent("Signs with", value: "Passkey")
                WalletUpgradeButton(title: "Upgrade to a quantum-safe account", viewModel: viewModel)
            case .upgradeStarted:
                LabeledContent("Signs with", value: "Passkey")
                WalletUpgradeButton(title: "Finish the upgrade", viewModel: viewModel)
            case .hybrid:
                LabeledContent("Signs with", value: "Passkey and device key")
            case let .otherSigners(addresses):
                Label("Other addresses sign for this account", systemImage: "exclamationmark.triangle")
                ForEach(addresses, id: \.self) { address in
                    Text(address.description)
                        .font(.footnote.monospaced())
                        .textSelection(.enabled)
                }
            case nil:
                ProgressView()
            }
        } header: {
            Text("Security")
        } footer: {
            WalletSecurityFooter(security: viewModel.security, supportsHybridAccounts: viewModel.supportsHybridAccounts)
        }
    }
}
