import SwiftUI

struct SendView: View {
    @State private var viewModel: SendViewModel
    @Environment(\.dismiss) private var dismiss

    init(viewModel: SendViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            Form {
                if let effects = viewModel.effects {
                    resultSection(digest: effects.digest)
                } else {
                    transferSection
                }
            }
            .navigationTitle("Send SUI")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(viewModel.effects == nil ? "Cancel" : "Done") {
                        dismiss()
                    }
                }
            }
            .interactiveDismissDisabled(viewModel.isSending)
            .errorAlert($viewModel.errorMessage)
        }
    }

    private var transferSection: some View {
        Group {
            Section {
                TextField("Recipient address", text: $viewModel.recipient, axis: .vertical)
                    .font(.body.monospaced())
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                TextField("Amount in SUI", text: $viewModel.amount)
                    .keyboardType(.decimalPad)
            } footer: {
                Text("The passkey is asked to sign only after the network simulates the transfer.")
            }
            Section {
                Button {
                    Task { await viewModel.send() }
                } label: {
                    if viewModel.isSending {
                        ProgressView()
                    } else {
                        Text("Send")
                    }
                }
                .disabled(!viewModel.canSend)
            }
        }
    }

    private func resultSection(digest: String) -> some View {
        Section("Sent") {
            LabeledContent("Transaction") {
                Text(digest)
                    .font(.footnote.monospaced())
                    .textSelection(.enabled)
            }
            if let transactionURL = viewModel.transactionURL {
                Link("View on Suiscan", destination: transactionURL)
            }
        }
    }
}
