import Foundation

public struct SponsoredTransferVector: Decodable, Sendable, CustomStringConvertible {
    public let name: String
    public let sender: String
    public let sponsor: String
    public let recipient: String
    public let amount: String?
    public let coins: [TransferVector.GasPayment]
    public let gasPrice: UInt64
    public let gasBudget: UInt64
    public let gasPayment: [TransferVector.GasPayment]
    public let transactionKind: Data
    public let transactionData: Data
    public let digest: String

    public var description: String {
        name
    }
}
