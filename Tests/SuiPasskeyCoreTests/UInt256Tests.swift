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

    @Test("Reports the carry out of the top word")
    func reportsAdditionOverflow() {
        let maximum = UInt256(words: [.max, .max, .max, .max])

        let (sum, overflow) = maximum.addingReportingOverflow(.one)

        #expect(sum == .zero)
        #expect(overflow)
        #expect(UInt256(words: [0, 0, 0, .max]).addingReportingOverflow(.one) == (UInt256(words: [0, 0, 1, 0]), false))
    }

    @Test("Reports the borrow out of the top word")
    func reportsSubtractionOverflow() {
        let (difference, overflow) = UInt256.zero.subtractingReportingOverflow(.one)

        #expect(difference == UInt256(words: [.max, .max, .max, .max]))
        #expect(overflow)
    }

    @Test("Reads bits from the least significant end")
    func readsBits() {
        let value = UInt256(words: [1 << 63, 0, 1, 0b10])

        #expect(value.bit(at: 1))
        #expect(!value.bit(at: 0))
        #expect(value.bit(at: 64))
        #expect(value.bit(at: 255))
        #expect(!value.bit(at: 254))
        #expect(!value.isOdd)
        #expect(UInt256.one.isOdd)
        #expect(UInt256.zero.isZero)
        #expect(!UInt256.one.isZero)
    }

    @Test("Stores words as limbs in reverse order")
    func storesLimbsLeastSignificantFirst() {
        #expect(UInt256(words: [1, 2, 3, 4]) == UInt256(limbs: [4, 3, 2, 1]))
    }

    @Test("Round-trips big-endian bytes")
    func roundTripsBigEndianBytes() {
        let bytes = Data((0..<32).map(UInt8.init))

        #expect(UInt256(bigEndianBytes: bytes).bigEndianBytes == bytes)
    }
}
