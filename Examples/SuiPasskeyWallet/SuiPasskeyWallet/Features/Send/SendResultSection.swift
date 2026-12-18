import SwiftUI

struct SendResultSection: View {
    let digest: String
    let transactionURL: URL?

    var body: some View {
        Section("Sent") {
            LabeledContent("Transaction") {
                Text(digest)
                    .font(.footnote.monospaced())
                    .textSelection(.enabled)
            }
            if let transactionURL {
                Link("View on Suiscan", destination: transactionURL)
            }
        }
    }
}
