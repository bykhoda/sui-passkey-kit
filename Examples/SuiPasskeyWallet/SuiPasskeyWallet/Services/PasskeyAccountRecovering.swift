import SuiPasskeyKit

protocol PasskeyAccountRecovering: Sendable {
    func recoverAccount(userName: String) async throws -> PasskeyAccount
}

extension PasskeyAccountRecoverer: PasskeyAccountRecovering {}
