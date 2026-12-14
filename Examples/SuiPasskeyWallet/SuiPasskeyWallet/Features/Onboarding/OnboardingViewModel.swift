import Foundation
import Observation
import SuiPasskeyKit

@MainActor
@Observable
final class OnboardingViewModel {
    var userName = ""
    var errorMessage: String?

    private(set) var isWorking = false

    let usesSoftwareAuthenticator: Bool

    private let registrar: PasskeyRegistrar
    private let recoverer: PasskeyAccountRecoverer
    private let onAccount: @MainActor (PasskeyAccount) -> Void

    init(dependencies: WalletDependencies, onAccount: @escaping @MainActor (PasskeyAccount) -> Void) {
        registrar = PasskeyRegistrar(authenticator: dependencies.authenticator, store: dependencies.store)
        recoverer = PasskeyAccountRecoverer(authenticator: dependencies.authenticator, store: dependencies.store)
        usesSoftwareAuthenticator = dependencies.usesSoftwareAuthenticator
        self.onAccount = onAccount
    }

    var canSubmit: Bool {
        !trimmedUserName.isEmpty && !isWorking
    }

    func createAccount() async {
        let userName = trimmedUserName
        await perform { try await self.registrar.register(userName: userName) }
    }

    func recoverAccount() async {
        let userName = trimmedUserName
        await perform { try await self.recoverer.recoverAccount(userName: userName) }
    }

    private var trimmedUserName: String {
        userName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func perform(_ operation: () async throws -> PasskeyAccount) async {
        guard canSubmit else {
            return
        }
        isWorking = true
        defer { isWorking = false }
        do {
            onAccount(try await operation())
        } catch {
            errorMessage = ErrorMessage.text(for: error)
        }
    }
}
