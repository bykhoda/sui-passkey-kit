import Foundation
import SuiPasskeyKit

enum ErrorMessage {
    /// Describes `error` for an alert, or returns `nil` when the user dismissed the passkey sheet.
    static func text(for error: any Error) -> String? {
        if error is CancellationError || error as? PasskeyAuthorizationError == .cancelled {
            return nil
        }
        if let error = error as? PasskeyTransactionError {
            return description(of: error)
        }
        if let error = error as? PasskeyAccountUpgradeError {
            return description(of: error)
        }
        if let error = error as? PasskeyPersistenceError {
            return "The account \(error.account.address) was created but could not be saved: \(error.underlyingError)"
        }
        if let error = error as? DevnetFaucet.Failure {
            let status = error.statusCode.map { "HTTP \($0)" } ?? "no HTTP response"
            return "The devnet faucet refused the request (\(status)). \(error.body ?? "Try again later.")"
        }
        if let error = error as? LocalizedError, let description = error.errorDescription {
            return description
        }
        return String(describing: error)
    }

    private static func description(of error: PasskeyAccountUpgradeError) -> String {
        switch error {
        case .alreadyUpgraded:
            "The account already signs with the passkey and the device key."
        case let .otherAliases(addresses):
            "Nothing was signed: \(addresses.map(\.description).joined(separator: ", ")) can also sign for the account, "
                + "and the upgrade would leave them able to. If you never added them, someone else can move its funds."
        case .aliasesOutOfDate:
            "The network has not shown the last change yet. The passkey still signs for the account, "
                + "so run the upgrade again in a moment."
        }
    }

    private static func description(of error: PasskeyTransactionError) -> String {
        switch error {
        case let .insufficientBalance(required, available):
            "The transfer and its gas need \(SUIAmount(mist: required).formatted), "
                + "but the account holds \(SUIAmount(mist: available).formatted)."
        case let .simulationFailed(message):
            "The network rejected the transfer in simulation, so nothing was signed. \(message ?? "")"
        case let .executionFailed(digest, message):
            "Transaction \(digest) failed and was charged gas. \(message ?? "")"
        case .sponsorshipMismatch:
            "The sponsor returned a different transaction or left the gas to this account, so nothing was signed."
        case let .gasPriceTooHigh(price):
            "The node reported a gas price of \(price) MIST, above the protocol maximum, so nothing was signed."
        case let .unexpectedEffects(digest):
            "The node answered with the effects of another transaction, \(digest)."
        }
    }
}
