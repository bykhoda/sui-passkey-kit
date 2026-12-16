import Foundation

/// A service that pays gas for transactions a passkey account sends, such as Enoki or a gas station of your backend.
public protocol SuiTransactionSponsor: Sendable {
    /// Returns `TransactionData` that runs `kind` for `sender`, with gas that the sponsor pays.
    func sponsor(_ kind: SuiTransactionKind, sender: SuiAddress) async throws -> SuiTransactionData

    /// Executes `transaction` with the sender's serialized signature and the sponsor's own, and returns its effects.
    ///
    /// A sponsor that hands back its signature can pass both to ``SuiGraphQLClient/execute(_:signatures:)``.
    func execute(_ transaction: SuiTransactionData, senderSignature: Data) async throws -> SuiTransactionEffects
}
