import Foundation
import SuiFoundation
import SuiPasskeyKit

extension TransferVector.GasPayment {
    public var reference: SuiObjectReference? {
        guard
            let objectID = SuiAddress(objectId),
            let version = UInt64(version),
            let digest = Data(base58Encoded: digest)
        else {
            return nil
        }
        return SuiObjectReference(objectID: objectID, version: version, digest: digest)
    }
}
