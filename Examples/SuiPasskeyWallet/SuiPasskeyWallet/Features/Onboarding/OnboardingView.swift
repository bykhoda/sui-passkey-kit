import SwiftUI

struct OnboardingView: View {
    @State private var viewModel: OnboardingViewModel

    init(viewModel: OnboardingViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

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
                    Button("Create account") {
                        Task { await viewModel.createAccount() }
                    }
                    Button("Recover account") {
                        Task { await viewModel.recoverAccount() }
                    }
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
}
