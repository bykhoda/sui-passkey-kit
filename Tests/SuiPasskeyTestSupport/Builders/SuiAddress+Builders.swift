import Foundation
import SuiPasskeyKit

extension SuiAddress {
    public static func filled(with byte: UInt8) -> SuiAddress {
        guard let address = SuiAddress(rawValue: Data(repeating: byte, count: length)) else {
            preconditionFailure("32 bytes always make an address")
        }
        return address
    }
}
