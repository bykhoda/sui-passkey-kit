import Foundation
import SuiFoundation
import SuiPasskeyTestSupport
import Testing

@Suite("Data encodings")
struct DataEncodingTests {
    @Test("Base64url round-trips without padding", arguments: [0, 1, 2, 3, 31, 32, 33])
    func base64URLRoundTrips(length: Int) {
        let data = Data((0..<length).map { UInt8(truncatingIfNeeded: $0 &* 37 &+ 250) })
        let encoded = data.base64URLEncodedString()

        #expect(!encoded.contains("="))
        #expect(!encoded.contains("+"))
        #expect(!encoded.contains("/"))
        #expect(Data(base64URLEncoded: encoded) == data)
    }

    @Test("Decodes a WebAuthn challenge")
    func decodesWebAuthnChallenge() {
        let challenge = ConformanceVectors.shared.registration.challenge

        #expect(Data(base64URLEncoded: "AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8") == challenge)
    }

    @Test("Rejects base64url strings with an impossible length")
    func rejectsImpossibleBase64URLLength() {
        #expect(Data(base64URLEncoded: "AAAAA") == nil)
    }

    @Test(
        "Rejects non-canonical base64url",
        arguments: ["QR", "QQ==", "QQ=", "A+/A", "A-_A ", " QQ", "Q Q"]
    )
    func rejectsNonCanonicalBase64URL(input: String) {
        #expect(Data(base64URLEncoded: input) == nil)
    }

    @Test("Hex round-trips with and without a prefix", arguments: ["0x00ff10", "00ff10"])
    func hexRoundTrips(input: String) {
        #expect(Data(hexString: input)?.hexString == "00ff10")
    }

    @Test("Rejects malformed hex", arguments: ["0", "0g", "zz", "+f", "-0", "0x+f", "\u{FF46}\u{FF46}"])
    func rejectsMalformedHex(input: String) {
        #expect(Data(hexString: input) == nil)
    }

    @Test(
        "Base58 matches the Bitcoin reference vectors",
        arguments: [
            ("", ""),
            ("61", "2g"),
            ("626262", "a3gV"),
            ("516b6fcd0f", "ABnLTmg"),
            ("00000000000000000000", "1111111111"),
            ("00eb15231dfceb60925886b67d065299925915aeb172c06647", "1NS17iag9jJgTHD1VXjvLCEnZuQ3rJDE9L"),
            ("73696d706c792061206c6f6e6720737472696e67", "2cFupjhnEsSn59qHXstmK2ffpLv2"),
        ]
    )
    func base58MatchesReferenceVectors(hex: String, base58: String) throws {
        let bytes = try #require(Data(hexString: hex))

        #expect(bytes.base58EncodedString() == base58)
        #expect(Data(base58Encoded: base58) == bytes)
    }

    @Test("Rejects characters outside the base58 alphabet", arguments: ["0", "O", "I", "l", "2g+", "2g "])
    func rejectsMalformedBase58(input: String) {
        #expect(Data(base58Encoded: input) == nil)
    }
}
