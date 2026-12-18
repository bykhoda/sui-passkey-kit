import SwiftUI

struct UpgradeView: View {
    @Bindable var viewModel: UpgradeViewModel

    var body: some View {
        NavigationStack {
            Form {
                if let result = viewModel.result {
                    UpgradeResultSection(result: result, transactionURL: viewModel.transactionURL)
                } else {
                    UpgradeExplanationSections(usesSoftwareDeviceKey: viewModel.usesSoftwareDeviceKey)
                    Section {
                        Button(action: upgrade) {
                            if viewModel.isUpgrading {
                                ProgressView()
                            } else {
                                Text("Upgrade")
                            }
                        }
                        .disabled(!viewModel.canUpgrade)
                    }
                }
            }
            .navigationTitle("Quantum-safe account")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(viewModel.result == nil ? "Cancel" : "Done", action: viewModel.close)
                        .disabled(viewModel.isUpgrading)
                }
            }
            .interactiveDismissDisabled(viewModel.isUpgrading)
            .errorAlert($viewModel.errorMessage)
        }
    }

    private func upgrade() {
        Task { await viewModel.upgrade() }
    }
}
