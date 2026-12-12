import Foundation
@testable import SuiPasskeyCore
import Testing

@Suite("UInt256")
struct UInt256Tests {
    @Test("Subtracts with borrow across words")
    func subtractsWithBorrow() {
        let wordBoundary = UInt256(words: [0, 0, 1, 0])
        let one = UInt256(words: [0, 0, 0, 1])

        #expect(wordBoundary - one == UInt256(words: [0, 0, 0, .max]))
    }

    @Test("Orders values by their most significant word")
    func ordersByMostSignificantWord() {
        #expect(UInt256(words: [0, .max, .max, .max]) < UInt256(words: [1, 0, 0, 0]))
    }

    @Test("Round-trips big-endian bytes")
    func roundTripsBigEndianBytes() {
        let bytes = Data((0..<32).map(UInt8.init))

        #expect(UInt256(bigEndianBytes: bytes).bigEndianBytes == bytes)
    }
}
