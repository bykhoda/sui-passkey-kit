import Foundation

/// A BLAKE2b hasher as specified in RFC 7693.
///
/// Sui derives addresses and intent digests with BLAKE2b-256.
package struct Blake2b: Sendable {
    package static let maximumOutputLength = 64

    private static let blockLength = 128
    private static let roundCount = 12

    private static let initializationVector: [UInt64] = [
        0x6A09_E667_F3BC_C908, 0xBB67_AE85_84CA_A73B, 0x3C6E_F372_FE94_F82B, 0xA54F_F53A_5F1D_36F1,
        0x510E_527F_ADE6_82D1, 0x9B05_688C_2B3E_6C1F, 0x1F83_D9AB_FB41_BD6B, 0x5BE0_CD19_137E_2179,
    ]

    private static let messageSchedule: [[Int]] = [
        [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15],
        [14, 10, 4, 8, 9, 15, 13, 6, 1, 12, 0, 2, 11, 7, 5, 3],
        [11, 8, 12, 0, 5, 2, 15, 13, 10, 14, 3, 6, 7, 1, 9, 4],
        [7, 9, 3, 1, 13, 12, 11, 14, 2, 6, 5, 10, 4, 0, 15, 8],
        [9, 0, 5, 7, 2, 4, 10, 15, 14, 1, 11, 12, 6, 8, 3, 13],
        [2, 12, 6, 10, 0, 11, 8, 3, 4, 13, 7, 5, 15, 14, 1, 9],
        [12, 5, 1, 15, 14, 13, 4, 10, 0, 7, 6, 3, 9, 2, 8, 11],
        [13, 11, 7, 14, 12, 1, 3, 9, 5, 0, 15, 4, 8, 6, 2, 10],
        [6, 15, 14, 9, 11, 3, 0, 8, 12, 2, 13, 7, 1, 4, 10, 5],
        [10, 2, 8, 4, 7, 6, 1, 5, 15, 11, 9, 14, 3, 12, 13, 0],
    ]

    private static let mixingSteps: [[Int]] = [
        [0, 4, 8, 12],
        [1, 5, 9, 13],
        [2, 6, 10, 14],
        [3, 7, 11, 15],
        [0, 5, 10, 15],
        [1, 6, 11, 12],
        [2, 7, 8, 13],
        [3, 4, 9, 14],
    ]

    private let outputLength: Int
    private var state: [UInt64]
    private var buffer: [UInt8] = []
    private var lowByteCount: UInt64 = 0
    private var highByteCount: UInt64 = 0

    /// Creates an unkeyed hasher.
    /// - Parameter outputLength: The digest length in bytes, from 1 to 64.
    package init(outputLength: Int = 32) {
        precondition(
            (1...Self.maximumOutputLength).contains(outputLength),
            "BLAKE2b output length must be between 1 and \(Self.maximumOutputLength) bytes"
        )
        self.outputLength = outputLength
        state = Self.initializationVector
        state[0] ^= 0x0101_0000 ^ UInt64(outputLength)
        buffer.reserveCapacity(Self.blockLength)
    }

    /// Computes the digest of `data` in a single pass.
    package static func hash(_ data: some DataProtocol, outputLength: Int = 32) -> Data {
        var hasher = Blake2b(outputLength: outputLength)
        hasher.update(data)
        return hasher.finalize()
    }

    /// Absorbs `data` into the hash state.
    package mutating func update(_ data: some DataProtocol) {
        var input = [UInt8](data)[...]
        while !input.isEmpty {
            if buffer.count == Self.blockLength {
                incrementByteCount(by: Self.blockLength)
                compress(buffer, isFinalBlock: false)
                buffer.removeAll(keepingCapacity: true)
            }
            let chunkLength = min(Self.blockLength - buffer.count, input.count)
            buffer.append(contentsOf: input.prefix(chunkLength))
            input = input.dropFirst(chunkLength)
        }
    }

    /// Returns the digest of all absorbed data without mutating the hasher.
    package func finalize() -> Data {
        var hasher = self
        hasher.incrementByteCount(by: hasher.buffer.count)
        hasher.buffer.append(contentsOf: repeatElement(0, count: Self.blockLength - hasher.buffer.count))
        hasher.compress(hasher.buffer, isFinalBlock: true)

        var digest = Data(capacity: Self.maximumOutputLength)
        for word in hasher.state {
            withUnsafeBytes(of: word.littleEndian) { digest.append(contentsOf: $0) }
        }
        return Data(digest.prefix(outputLength))
    }

    private mutating func incrementByteCount(by count: Int) {
        let (sum, overflow) = lowByteCount.addingReportingOverflow(UInt64(count))
        lowByteCount = sum
        if overflow {
            highByteCount &+= 1
        }
    }

    private mutating func compress(_ block: [UInt8], isFinalBlock: Bool) {
        let messageWords = (0..<16).map { (wordIndex: Int) -> UInt64 in
            Self.littleEndianWord(in: block, at: wordIndex * 8)
        }

        var work = state + Self.initializationVector
        work[12] ^= lowByteCount
        work[13] ^= highByteCount
        if isFinalBlock {
            work[14] = ~work[14]
        }

        for round in 0..<Self.roundCount {
            let schedule = Self.messageSchedule[round % Self.messageSchedule.count]
            for (step, indices) in Self.mixingSteps.enumerated() {
                Self.mix(&work, indices, messageWords[schedule[2 * step]], messageWords[schedule[2 * step + 1]])
            }
        }

        for index in 0..<8 {
            state[index] ^= work[index] ^ work[index + 8]
        }
    }

    private static func littleEndianWord(in bytes: [UInt8], at offset: Int) -> UInt64 {
        var word: UInt64 = 0
        for byteIndex in 0..<8 {
            let byte = UInt64(bytes[offset + byteIndex])
            word |= byte << UInt64(8 * byteIndex)
        }
        return word
    }

    private static func mix(_ work: inout [UInt64], _ indices: [Int], _ x: UInt64, _ y: UInt64) {
        let a = indices[0]
        let b = indices[1]
        let c = indices[2]
        let d = indices[3]
        work[a] = work[a] &+ work[b] &+ x
        work[d] = rotateRight(work[d] ^ work[a], by: 32)
        work[c] = work[c] &+ work[d]
        work[b] = rotateRight(work[b] ^ work[c], by: 24)
        work[a] = work[a] &+ work[b] &+ y
        work[d] = rotateRight(work[d] ^ work[a], by: 16)
        work[c] = work[c] &+ work[d]
        work[b] = rotateRight(work[b] ^ work[c], by: 63)
    }

    private static func rotateRight(_ value: UInt64, by count: UInt64) -> UInt64 {
        (value >> count) | (value << (64 - count))
    }
}
