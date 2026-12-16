import Foundation

protocol SuiTransactionSigning: Sendable {
    var sender: SuiAddress { get }

    func serializedSignature(forTransaction transactionData: Data) async throws -> Data
}
