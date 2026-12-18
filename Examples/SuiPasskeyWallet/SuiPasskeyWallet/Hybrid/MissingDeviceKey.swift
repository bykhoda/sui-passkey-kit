import Foundation
import SuiPasskeyKit

struct MissingDeviceKey: LocalizedError {
    let address: SuiAddress

    var errorDescription: String? {
        "The device key \(address) that signs for this account is not on this device."
    }
}
