internal import SuiFoundation
import Foundation

/// BCS-serialized `TransactionData`: the bytes a passkey signs and a node executes.
public struct SuiTransactionData: Hashable, Sendable {
    private static let versionOneTag: UInt8 = 0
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

    /// Builds a transaction that runs `kind` for `sender`, paying gas as `gasData` says, with no expiration.
    public init(kind: SuiTransactionKind, sender: SuiAddress, gasData: SuiGasData) {
        var encoder = BCSEncoder()
        encoder.encode(byte: Self.versionOneTag)
        encoder.encode(rawBytes: kind.bcsRepresentation)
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
        SuiTransactionData(kind: .transferSUI(amount: amount, to: recipient), sender: sender, gasData: gasData)
    }

    /// Builds a transaction that sends every coin in `gasData` to `recipient`, less the gas it uses.
    ///
    /// The coins themselves are sent, so `gasData` must name coins that `sender` owns and `sender` as their owner.
    public static func transferAllSUI(to recipient: SuiAddress, sender: SuiAddress, gasData: SuiGasData) -> SuiTransactionData {
        SuiTransactionData(kind: .transferAllSUI(to: recipient), sender: sender, gasData: gasData)
    }

    /// Returns the gas data when these bytes run exactly `kind` for `sender`, and `nil` otherwise.
    ///
    /// The expiration that follows the gas data is not inspected.
    package func gasData(ifRunning kind: SuiTransactionKind, for sender: SuiAddress) -> SuiGasData? {
        let prefix = Data([Self.versionOneTag]) + kind.bcsRepresentation + sender.rawValue
        guard bcsRepresentation.starts(with: prefix) else {
            return nil
        }
        var decoder = BCSDecoder(data: Data(bcsRepresentation.dropFirst(prefix.count)))
        return Self.decodeGasData(from: &decoder)
    }

    private static func encode(_ gasData: SuiGasData, into encoder: inout BCSEncoder) {
        encoder.encode(uleb128: gasData.payment.count)
        for reference in gasData.payment {
            reference.encode(into: &encoder)
        }
        encoder.encode(rawBytes: gasData.owner.rawValue)
        encoder.encode(uint64: gasData.price)
        encoder.encode(uint64: gasData.budget)
    }

    private static func decodeGasData(from decoder: inout BCSDecoder) -> SuiGasData? {
        guard
            let paymentCount = try? decoder.decodeULEB128(),
            paymentCount <= SuiGasData.maximumPaymentCount
        else {
            return nil
        }
        var payment: [SuiObjectReference] = []
        for _ in 0..<paymentCount {
            guard let reference = SuiObjectReference(decoder: &decoder) else {
                return nil
            }
            payment.append(reference)
        }
        guard
            let ownerBytes = try? decoder.decodeRawBytes(count: SuiAddress.length),
            let owner = SuiAddress(rawValue: ownerBytes),
            let price = try? decoder.decodeUInt64(),
            let budget = try? decoder.decodeUInt64()
        else {
            return nil
        }
        return SuiGasData(payment: payment, owner: owner, price: price, budget: budget)
    }
}
