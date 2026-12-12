import Foundation
import SuiFoundation
import SuiPasskeyTestSupport
import Testing

@Suite("BLAKE2b")
struct Blake2bTests {
    @Test("Matches the reference digest", arguments: ConformanceVectors.shared.blake2b)
    func matchesReferenceDigest(vector: Blake2bVector) {
        #expect(Blake2b.hash(vector.input, outputLength: vector.outputLength) == vector.digest)
    }

    @Test("Incremental updates produce the one-shot digest", arguments: [1, 7, 64, 127, 128, 129, 500])
    func incrementalUpdatesMatchOneShot(chunkLength: Int) throws {
        let vector = try #require(ConformanceVectors.shared.blake2b.first { $0.input.count == 1_000 })
        var hasher = Blake2b(outputLength: vector.outputLength)
        var remaining = vector.input
        while !remaining.isEmpty {
            hasher.update(remaining.prefix(chunkLength))
            remaining = remaining.dropFirst(chunkLength)
        }

        #expect(hasher.finalize() == vector.digest)
    }

    @Test("Finalizing leaves the hasher reusable")
    func finalizeDoesNotConsumeState() {
        var hasher = Blake2b()
        hasher.update(Data("abc".utf8))

        let firstDigest = hasher.finalize()
        let secondDigest = hasher.finalize()

        #expect(firstDigest == secondDigest)
    }
}
