import Foundation

public struct TransferAllVector: Decodable, Sendable, CustomStringConvertible {
    public let name: String
    public let sender: String
    public let recipient: String
    public let gasPrice: UInt64
    public let gasBudget: UInt64
    public let gasPayment: [TransferVector.GasPayment]
    public let transactionData: Data
    public let digest: String

    public var description: String {
        name
    }
}
