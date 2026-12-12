import Foundation
@testable import SuiPasskeyCore
import SuiPasskeyTestSupport
import Testing

@Suite("Sui address")
struct SuiAddressTests {
    @Test("Parses the canonical form in either case and prints it in lowercase")
    func parsesCanonicalForm() throws {
        let reference = ConformanceVectors.shared.publicKey.suiAddress

        let lowercase = try #require(SuiAddress(reference))
        let uppercase = try #require(SuiAddress("0x" + reference.dropFirst(2).uppercased()))

        #expect(lowercase.description == reference)
        #expect(uppercase == lowercase)
    }

    @Test(
        "Rejects anything but 0x and 64 hexadecimal digits",
        arguments: [
            "",
            "0x",
            "0x2",
            String(repeating: "a", count: 64),
            "0x" + String(repeating: "g", count: 64),
            "0x" + String(repeating: "a", count: 66),
        ]
    )
    func rejectsNonCanonicalForms(input: String) {
        #expect(SuiAddress(input) == nil)
    }

    @Test("Requires exactly 32 bytes", arguments: [0, 31, 33])
    func rejectsWrongLength(length: Int) {
        #expect(SuiAddress(rawValue: Data(repeating: 0, count: length)) == nil)
    }
}
