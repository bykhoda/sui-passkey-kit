import SwiftUI

struct UpgradeResultSection: View {
    let result: AccountUpgradeResult
    let transactionURL: URL?

    var body: some View {
        Section {
            switch result {
            case let .upgraded(digest):
                LabeledContent("Transaction") {
                    Text(digest)
                        .font(.footnote.monospaced())
                        .textSelection(.enabled)
                }
                if let transactionURL {
                    Link("View on Suiscan", destination: transactionURL)
                }
            case .alreadyUpgraded:
                Text("The account already signs with the passkey and the device key.")
            }
        } header: {
            Text("Upgraded")
        } footer: {
            Text("The passkey alone no longer signs for the account.")
        }
    }
}
