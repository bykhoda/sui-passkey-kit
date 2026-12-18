import SwiftUI

struct OnboardingView: View {
    @Bindable var viewModel: OnboardingViewModel

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Account name", text: $viewModel.userName)
                        .textContentType(.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } footer: {
                    Text("The system shows this name for the passkey.")
                }
                Section {
                    Button("Create account", action: createAccount)
                    Button("Recover account", action: recoverAccount)
                } footer: {
                    Text("Recovery asks the passkey for two signatures and derives its public key from them.")
                }
                .disabled(!viewModel.canSubmit)
                if viewModel.usesSoftwareAuthenticator {
                    SoftwareAuthenticatorNotice()
                }
            }
            .overlay {
                if viewModel.isWorking {
                    ProgressView()
                }
            }
            .navigationTitle("Sui Wallet")
            .errorAlert($viewModel.errorMessage)
        }
    }

    private func createAccount() {
        Task { await viewModel.createAccount() }
    }

    private func recoverAccount() {
        Task { await viewModel.recoverAccount() }
    }
}
