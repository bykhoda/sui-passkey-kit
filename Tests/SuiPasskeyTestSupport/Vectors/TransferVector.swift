import Foundation

public struct TransferVector: Decodable, Sendable, CustomStringConvertible {
    public struct GasPayment: Decodable, Sendable {
        public let objectId: String
        public let version: String
        public let digest: String
    }

    public let name: String
    public let sender: String
    public let recipient: String
    public let amount: String
    public let gasPrice: UInt64
    public let gasBudget: UInt64
    public let gasPayment: [GasPayment]
    public let transactionData: Data
    public let digest: String

    public var description: String {
        name
    }
}
