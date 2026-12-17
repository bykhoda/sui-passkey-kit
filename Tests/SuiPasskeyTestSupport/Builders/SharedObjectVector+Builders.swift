import Foundation
import SuiPasskeyKit

extension SharedObjectVector {
    package var reference: SuiSharedObjectReference? {
        guard
            let objectID = SuiAddress(objectId),
            let initialSharedVersion = UInt64(initialSharedVersion)
        else {
            return nil
        }
        return SuiSharedObjectReference(objectID: objectID, initialSharedVersion: initialSharedVersion)
    }
}
