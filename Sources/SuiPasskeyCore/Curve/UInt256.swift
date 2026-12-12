import Foundation

struct UInt256: Hashable, Comparable, Sendable {
    static let byteCount = 32
    static let bitWidth = 256
    static let zero = UInt256(words: [0, 0, 0, 0])
    static let one = UInt256(words: [0, 0, 0, 1])

    static let limbCount = 4
    private static let bytesPerLimb = 8
    private static let bitsPerLimb = 64

    let limbs: [UInt64]

    init(words: [UInt64]) {
        self.init(limbs: words.reversed())
    }

    init(limbs: [UInt64]) {
        precondition(limbs.count == Self.limbCount, "UInt256 requires exactly four 64-bit limbs")
        self.limbs = limbs
    }

    init(bigEndianBytes bytes: some Collection<UInt8>) {
        precondition(bytes.count == Self.byteCount, "UInt256 requires exactly 32 bytes")
        let bytes = Array(bytes)
        var limbs = [UInt64](repeating: 0, count: Self.limbCount)
        for limbIndex in 0..<Self.limbCount {
            let start = (Self.limbCount - 1 - limbIndex) * Self.bytesPerLimb
            var limb: UInt64 = 0
            for byte in bytes[start..<start + Self.bytesPerLimb] {
                limb = limb << 8 | UInt64(byte)
            }
            limbs[limbIndex] = limb
        }
        self.init(limbs: limbs)
    }

    var bigEndianBytes: Data {
        var data = Data(capacity: Self.byteCount)
        for limb in limbs.reversed() {
            withUnsafeBytes(of: limb.bigEndian) { data.append(contentsOf: $0) }
        }
        return data
    }

    var isZero: Bool {
        limbs.allSatisfy { $0 == 0 }
    }

    var isOdd: Bool {
        limbs[0] & 1 == 1
    }

    func bit(at index: Int) -> Bool {
        let limb = limbs[index / Self.bitsPerLimb]
        return limb >> UInt64(index % Self.bitsPerLimb) & 1 == 1
    }

    func addingReportingOverflow(_ other: UInt256) -> (partialValue: UInt256, overflow: Bool) {
        var sum = [UInt64](repeating: 0, count: Self.limbCount)
        var carry = false
        for index in 0..<Self.limbCount {
            let (partial, firstOverflow) = limbs[index].addingReportingOverflow(other.limbs[index])
            let (result, secondOverflow) = partial.addingReportingOverflow(carry ? 1 : 0)
            sum[index] = result
            carry = firstOverflow || secondOverflow
        }
        return (UInt256(limbs: sum), carry)
    }

    func subtractingReportingOverflow(_ other: UInt256) -> (partialValue: UInt256, overflow: Bool) {
        var difference = [UInt64](repeating: 0, count: Self.limbCount)
        var borrow = false
        for index in 0..<Self.limbCount {
            let (partial, firstOverflow) = limbs[index].subtractingReportingOverflow(other.limbs[index])
            let (result, secondOverflow) = partial.subtractingReportingOverflow(borrow ? 1 : 0)
            difference[index] = result
            borrow = firstOverflow || secondOverflow
        }
        return (UInt256(limbs: difference), borrow)
    }

    static func < (lhs: UInt256, rhs: UInt256) -> Bool {
        for index in stride(from: limbCount - 1, through: 0, by: -1) where lhs.limbs[index] != rhs.limbs[index] {
            return lhs.limbs[index] < rhs.limbs[index]
        }
        return false
    }

    static func - (lhs: UInt256, rhs: UInt256) -> UInt256 {
        let (difference, underflow) = lhs.subtractingReportingOverflow(rhs)
        precondition(!underflow, "UInt256 subtraction underflow")
        return difference
    }
}
