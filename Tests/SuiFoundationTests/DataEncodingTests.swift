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
}
