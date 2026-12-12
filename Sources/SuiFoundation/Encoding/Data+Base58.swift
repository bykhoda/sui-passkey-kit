import Foundation

extension Data {
    private static let base58Alphabet = Array("123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz")
    private static let base58Radix = 58
    private static let base58Digits: [Character: Int] = Dictionary(
        uniqueKeysWithValues: base58Alphabet.enumerated().map { ($0.element, $0.offset) }
    )

    /// Creates data from a Bitcoin-alphabet base58 string, the encoding of Sui object and transaction digests.
    package init?(base58Encoded string: String) {
        var bytes: [UInt8] = []
        for character in string {
            guard let digit = Self.base58Digits[character] else {
                return nil
            }
            var carry = digit
            for index in bytes.indices.reversed() {
                carry += Int(bytes[index]) * Self.base58Radix
                bytes[index] = UInt8(carry & 0xFF)
                carry >>= 8
            }
            while carry > 0 {
                bytes.insert(UInt8(carry & 0xFF), at: 0)
                carry >>= 8
            }
        }
        let leadingZeros = string.prefix { $0 == Self.base58Alphabet[0] }.count
        self.init(repeating: 0, count: leadingZeros)
        append(contentsOf: bytes)
    }

    /// Returns a Bitcoin-alphabet base58 representation.
    package func base58EncodedString() -> String {
        var digits: [Int] = []
        for byte in self {
            var carry = Int(byte)
            for index in digits.indices.reversed() {
                carry += digits[index] << 8
                digits[index] = carry % Self.base58Radix
                carry /= Self.base58Radix
            }
            while carry > 0 {
                digits.insert(carry % Self.base58Radix, at: 0)
                carry /= Self.base58Radix
            }
        }
        let leadingZeros = prefix { $0 == 0 }.count
        let characters: [Character] = digits.map { Self.base58Alphabet[$0] }
        let zeroPrefix = String(repeating: Self.base58Alphabet[0], count: leadingZeros)
        return zeroPrefix + String(characters)
    }
}
