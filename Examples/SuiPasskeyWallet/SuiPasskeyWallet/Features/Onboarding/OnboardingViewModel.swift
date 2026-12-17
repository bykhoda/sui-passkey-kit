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

    private let registrar: any PasskeyAccountRegistering
    private let recoverer: any PasskeyAccountRecovering

    @ObservationIgnored private weak var coordinator: (any OnboardingRoutable)?

    init(
        registrar: any PasskeyAccountRegistering,
        recoverer: any PasskeyAccountRecovering,
        usesSoftwareAuthenticator: Bool,
        coordinator: any OnboardingRoutable
    ) {
        self.registrar = registrar
        self.recoverer = recoverer
        self.usesSoftwareAuthenticator = usesSoftwareAuthenticator
        self.coordinator = coordinator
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
            let account = try await operation()
            coordinator?.openWallet(for: account)
        } catch {
            errorMessage = ErrorMessage.text(for: error)
        }
    }
}
