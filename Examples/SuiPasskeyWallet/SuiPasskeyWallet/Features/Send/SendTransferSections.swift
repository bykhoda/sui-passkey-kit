import SwiftUI

struct SendTransferSections: View {
    @Bindable var viewModel: SendViewModel

    var body: some View {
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
            Button(action: send) {
                if viewModel.isSending {
                    ProgressView()
                } else {
                    Text("Send")
                }
            }
            .disabled(!viewModel.canSend)
        }
    }

    private func send() {
        Task { await viewModel.send() }
    }
}
