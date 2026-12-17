import Foundation
@testable import SuiPasskeyKit

actor SuiTransactionSignerStub: SuiTransactionSigning {
    nonisolated let sender: SuiAddress

    private(set) var signedTransactions: [Data] = []

    private let signature: Data
    private let cancelsTaskOnSign: Bool

    init(sender: SuiAddress, signature: Data, cancelsTaskOnSign: Bool = false) {
        self.sender = sender
        self.signature = signature
        self.cancelsTaskOnSign = cancelsTaskOnSign
    }

    func serializedSignature(forTransaction transactionData: Data) -> Data {
        signedTransactions.append(transactionData)
        if cancelsTaskOnSign {
            withUnsafeCurrentTask { $0?.cancel() }
        }
        return signature
    }
}
