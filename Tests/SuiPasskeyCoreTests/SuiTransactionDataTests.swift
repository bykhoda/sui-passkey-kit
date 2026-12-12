import Foundation
@testable import SuiPasskeyCore
import SuiFoundation
import SuiPasskeyTestSupport
import Testing

@Suite("Sui transaction data")
struct SuiTransactionDataTests {
    @Test("Serializes a SUI transfer like the TS SDK", .tags(.conformance), arguments: ConformanceVectors.shared.transfers)
    func serializesTransferLikeTypeScript(vector: TransferVector) throws {
        let sender = try #require(SuiAddress(vector.sender))
        let payment = try vector.gasPayment.map { coin in
            let objectID = try #require(SuiAddress(coin.objectId))
            let version = try #require(UInt64(coin.version))
            let digest = try #require(Data(base58Encoded: coin.digest))
            return try #require(SuiObjectReference(objectID: objectID, version: version, digest: digest))
        }
        let gasData = SuiGasData(payment: payment, owner: sender, price: vector.gasPrice, budget: vector.gasBudget)

        let transaction = SuiTransactionData.transferSUI(
            amount: try #require(UInt64(vector.amount)),
            to: try #require(SuiAddress(vector.recipient)),
            sender: sender,
            gasData: gasData
        )

        #expect(transaction.bcsRepresentation == vector.transactionData)
        #expect(transaction.digest == vector.digest)
    }

    @Test("Keeps bytes from another builder as they are")
    func wrapsForeignBytes() {
        let bytes = Data([0x00, 0x01, 0x02])

        #expect(SuiTransactionData(bcsRepresentation: bytes).bcsRepresentation == bytes)
    }

    @Test("Rejects object digests that are not 32 bytes", arguments: [0, 31, 33])
    func rejectsMalformedDigests(length: Int) throws {
        let objectID = try #require(SuiAddress(rawValue: Data(repeating: 1, count: SuiAddress.length)))

        #expect(SuiObjectReference(objectID: objectID, version: 1, digest: Data(repeating: 2, count: length)) == nil)
    }
}
