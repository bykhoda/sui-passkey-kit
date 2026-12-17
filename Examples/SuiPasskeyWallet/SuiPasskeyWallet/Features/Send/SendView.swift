import SwiftUI

struct SendView: View {
    @Bindable var viewModel: SendViewModel

    var body: some View {
        NavigationStack {
            Form {
                if let effects = viewModel.effects {
                    SendResultSection(digest: effects.digest, transactionURL: viewModel.transactionURL)
                } else {
                    SendTransferSections(viewModel: viewModel)
                }
            }
            .navigationTitle("Send SUI")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(viewModel.effects == nil ? "Cancel" : "Done", action: viewModel.close)
                }
            }
            .interactiveDismissDisabled(viewModel.isSending)
            .errorAlert($viewModel.errorMessage)
        }
    }
}
