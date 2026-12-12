import Foundation
@testable import SuiPasskeyKit
import Testing

@Suite("System random data generator")
struct SystemRandomDataGeneratorTests {
    @Test("Returns the requested number of bytes", arguments: [0, 1, 16, 32])
    func returnsRequestedCount(count: Int) {
        #expect(SystemRandomDataGenerator().randomData(count: count).count == count)
    }

    @Test("Never repeats a 32-byte challenge")
    func returnsFreshData() {
        let generator = SystemRandomDataGenerator()

        let first = generator.randomData(count: 32)
        let second = generator.randomData(count: 32)

        #expect(first != second)
    }
}
