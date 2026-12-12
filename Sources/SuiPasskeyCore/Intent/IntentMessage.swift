internal import SuiFoundation
import Foundation

/// A message wrapped with its intent, as signed by every Sui signature scheme.
public struct IntentMessage: Equatable, Sendable {
    private static let intentVersion: UInt8 = 0
    private static let applicationID: UInt8 = 0
    private static let digestLength = 32

    /// What the message authorizes, such as a transaction or a personal message.
    public let scope: IntentScope
    /// The BCS-serialized payload that follows the intent.
    public let value: Data

    private init(scope: IntentScope, value: Data) {
        self.scope = scope
        self.value = value
    }

    /// Wraps BCS-serialized `TransactionData`.
    public static func transaction(_ transactionData: Data) -> IntentMessage {
        IntentMessage(scope: .transactionData, value: transactionData)
    }

    /// Wraps an arbitrary personal message as a BCS `vector<u8>`.
    public static func personalMessage(_ message: Data) -> IntentMessage {
        var encoder = BCSEncoder()
        encoder.encode(byteVector: message)
        return IntentMessage(scope: .personalMessage, value: encoder.data)
    }

    /// The intent bytes followed by the payload, as hashed into ``digest``.
    public var serializedRepresentation: Data {
        Data([scope.rawValue, Self.intentVersion, Self.applicationID]) + value
    }

    /// The BLAKE2b-256 digest that the passkey signs as its WebAuthn challenge.
    public var digest: Data {
        Blake2b.hash(serializedRepresentation, outputLength: Self.digestLength)
    }
}
