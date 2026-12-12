import Foundation

/// A fixed-width unsigned integer, just wide enough to compare and reduce P-256 scalars.
struct UInt256: Comparable, Sendable {
    static let byteCount = 32
    static let zero = UInt256(words: [0, 0, 0, 0])

    private static let wordCount = 4
    private static let bytesPerWord = 8

    private let words: [UInt64]

    init(words: [UInt64]) {
        precondition(words.count == Self.wordCount, "UInt256 requires exactly four 64-bit words")
        self.words = words
    }

    init(bigEndianBytes bytes: some Collection<UInt8>) {
        precondition(bytes.count == Self.byteCount, "UInt256 requires exactly 32 bytes")
        let bytes = Array(bytes)
        words = (0..<Self.wordCount).map { wordIndex in
            let start = wordIndex * Self.bytesPerWord
            return bytes[start..<start + Self.bytesPerWord].reduce(0) { $0 << 8 | UInt64($1) }
        }
    }

    var bigEndianBytes: Data {
        var data = Data(capacity: Self.byteCount)
        for word in words {
            withUnsafeBytes(of: word.bigEndian) { data.append(contentsOf: $0) }
        }
        return data
    }

    static func < (lhs: UInt256, rhs: UInt256) -> Bool {
        lhs.words.lexicographicallyPrecedes(rhs.words)
    }

    static func - (lhs: UInt256, rhs: UInt256) -> UInt256 {
        precondition(lhs >= rhs, "UInt256 subtraction underflow")
        var difference = [UInt64](repeating: 0, count: wordCount)
        var borrow: UInt64 = 0
        for index in stride(from: wordCount - 1, through: 0, by: -1) {
            let (partial, firstOverflow) = lhs.words[index].subtractingReportingOverflow(rhs.words[index])
            let (result, secondOverflow) = partial.subtractingReportingOverflow(borrow)
            difference[index] = result
            borrow = firstOverflow || secondOverflow ? 1 : 0
        }
        return UInt256(words: difference)
    }
}
