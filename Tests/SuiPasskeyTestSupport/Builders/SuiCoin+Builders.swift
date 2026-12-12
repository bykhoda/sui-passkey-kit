import Foundation
import SuiPasskeyKit

extension SuiCoin {
    public static func filled(with byte: UInt8, balance: UInt64) -> SuiCoin {
        let digest = Data(repeating: byte, count: SuiObjectReference.digestLength)
        guard let reference = SuiObjectReference(objectID: .filled(with: byte), version: 1, digest: digest) else {
            preconditionFailure("A 32-byte digest always makes a reference")
        }
        return SuiCoin(reference: reference, balance: balance)
    }
}
