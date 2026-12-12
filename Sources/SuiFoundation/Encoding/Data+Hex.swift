import Foundation

extension Data {
    private static let lowercaseHexDigits = Array("0123456789abcdef")

    /// Creates data from a hexadecimal string, with or without a `0x` prefix.
    package init?(hexString: String) {
        let digits = hexString.hasPrefix("0x") ? hexString.dropFirst(2) : Substring(hexString)
        guard
            digits.count.isMultiple(of: 2),
            digits.allSatisfy({ $0.isASCII && $0.isHexDigit })
        else {
            return nil
        }
        var bytes = [UInt8]()
        bytes.reserveCapacity(digits.count / 2)
        var index = digits.startIndex
        while index < digits.endIndex {
            let next = digits.index(index, offsetBy: 2)
            guard let byte = UInt8(digits[index..<next], radix: 16) else {
                return nil
            }
            bytes.append(byte)
            index = next
        }
        self.init(bytes)
    }

    /// Returns a lowercase hexadecimal representation without a prefix.
    package var hexString: String {
        String(flatMap { byte in
            [Self.lowercaseHexDigits[Int(byte >> 4)], Self.lowercaseHexDigits[Int(byte & 0x0F)]]
        })
    }
}
