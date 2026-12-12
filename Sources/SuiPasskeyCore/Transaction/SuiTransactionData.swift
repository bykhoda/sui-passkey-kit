internal import SuiFoundation
import Foundation

/// BCS-serialized `TransactionData`: the bytes a passkey signs and a node executes.
public struct SuiTransactionData: Hashable, Sendable {
    private static let versionOneTag: UInt8 = 0
    private static let programmableTransactionTag: UInt8 = 0
    private static let noExpirationTag: UInt8 = 0
    private static let digestDomain = Data("TransactionData::".utf8)
    private static let digestLength = 32

    public let bcsRepresentation: Data

    /// The transaction digest: base58 of BLAKE2b-256 over `TransactionData::` and the BCS bytes.
    public var digest: String {
        Blake2b.hash(Self.digestDomain + bcsRepresentation, outputLength: Self.digestLength).base58EncodedString()
    }

    /// Wraps transaction bytes produced by another builder.
    public init(bcsRepresentation: Data) {
        self.bcsRepresentation = bcsRepresentation
    }

    init(sender: SuiAddress, gasData: SuiGasData, transaction: ProgrammableTransaction) {
        var encoder = BCSEncoder()
        encoder.encode(byte: Self.versionOneTag)
        encoder.encode(byte: Self.programmableTransactionTag)
        transaction.encode(into: &encoder)
        encoder.encode(rawBytes: sender.rawValue)
        Self.encode(gasData, into: &encoder)
        encoder.encode(byte: Self.noExpirationTag)
        bcsRepresentation = encoder.data
    }

    /// Builds a transaction that splits `amount` MIST off the gas coin and sends it to `recipient`.
    public static func transferSUI(
        amount: UInt64,
        to recipient: SuiAddress,
        sender: SuiAddress,
        gasData: SuiGasData
    ) -> SuiTransactionData {
        var amountEncoder = BCSEncoder()
        amountEncoder.encode(uint64: amount)
        let transaction = ProgrammableTransaction(
            inputs: [.pure(amountEncoder.data), .pure(recipient.rawValue)],
            commands: [
                .splitCoins(.gasCoin, amounts: [.input(0)]),
                .transferObjects([.nestedResult(command: 0, result: 0)], recipient: .input(1)),
            ]
        )
        return SuiTransactionData(sender: sender, gasData: gasData, transaction: transaction)
    }

    private static func encode(_ gasData: SuiGasData, into encoder: inout BCSEncoder) {
        encoder.encode(uleb128: gasData.payment.count)
        for reference in gasData.payment {
            encoder.encode(rawBytes: reference.objectID.rawValue)
            encoder.encode(uint64: reference.version)
            encoder.encode(byteVector: reference.digest)
        }
        encoder.encode(rawBytes: gasData.owner.rawValue)
        encoder.encode(uint64: gasData.price)
        encoder.encode(uint64: gasData.budget)
    }
}
