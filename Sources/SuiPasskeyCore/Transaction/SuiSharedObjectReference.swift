import Foundation

package struct SuiSharedObjectReference: Hashable, Sendable {
    package let objectID: SuiAddress
    package let initialSharedVersion: UInt64

    package init(objectID: SuiAddress, initialSharedVersion: UInt64) {
        self.objectID = objectID
        self.initialSharedVersion = initialSharedVersion
    }
}
