import SuiPasskeyKit

protocol PasskeyAccountRegistering: Sendable {
    func register(userName: String) async throws -> PasskeyAccount
}

extension PasskeyRegistrar: PasskeyAccountRegistering {}
