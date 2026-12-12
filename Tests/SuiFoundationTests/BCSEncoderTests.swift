import Foundation
import SuiFoundation
import SuiPasskeyTestSupport
import Testing

@Suite("BCS encoder")
struct BCSEncoderTests {
    @Test("Encodes ULEB128 like the reference encoder", arguments: ConformanceVectors.shared.uleb128)
    func encodesULEB128(vector: ULEB128Vector) {
        var encoder = BCSEncoder()
        encoder.encode(uleb128: vector.value)

        #expect(encoder.data == vector.encoded)
    }

    @Test("Prefixes byte vectors with their length")
    func encodesByteVector() {
        let payload = Data(repeating: 0xAB, count: 300)
        var encoder = BCSEncoder()
        encoder.encode(byteVector: payload)

        #expect(encoder.data == Data([0xAC, 0x02]) + payload)
    }

    @Test("Encodes strings as UTF-8 byte vectors")
    func encodesString() {
        var encoder = BCSEncoder()
        encoder.encode(string: "Sui")

        #expect(encoder.data == Data([0x03, 0x53, 0x75, 0x69]))
    }
}
