import CryptoKit
import Foundation
@testable import SuiPasskeyWallet
import Testing

@Suite("WebAuthn encoding")
struct WebAuthnEncodingTests {
    @Test("Client data uses unpadded base64url for the challenge")
    func clientDataJSON() throws {
        let json = WebAuthnEncoding.clientDataJSON(type: "webauthn.get", challenge: Data([0xFB, 0xFF]), relyingPartyID: "example.com")

        let object = try #require(try JSONSerialization.jsonObject(with: json) as? [String: Any])
        #expect(object["type"] as? String == "webauthn.get")
        #expect(object["challenge"] as? String == "-_8")
        #expect(object["origin"] as? String == "https://example.com")
    }

    @Test("Authenticator data is the relying party hash, the flags and a big-endian counter")
    func authenticatorData() {
        let data = WebAuthnEncoding.authenticatorData(relyingPartyID: "example.com", flags: 0x05, signatureCounter: 0x0102_0304)

        #expect(data.prefix(32) == Data(SHA256.hash(data: Data("example.com".utf8))))
        #expect(Array(data.dropFirst(32)) == [0x05, 0x01, 0x02, 0x03, 0x04])
    }

    @Test("Attested credential data carries a COSE EC2 P-256 key for ES256")
    func attestedCredentialData() {
        let publicKey = P256.Signing.PrivateKey().publicKey
        let credentialID = Data(repeating: 0x11, count: 16)

        let data = WebAuthnEncoding.attestedCredentialData(credentialID: credentialID, publicKey: publicKey)

        let coordinates = publicKey.rawRepresentation
        var expected = Data(count: 16)
        expected.append(contentsOf: [0x00, 0x10])
        expected.append(credentialID)
        expected.append(contentsOf: [0xA5, 0x01, 0x02, 0x03, 0x26, 0x20, 0x01, 0x21, 0x58, 0x20])
        expected.append(coordinates.prefix(32))
        expected.append(contentsOf: [0x22, 0x58, 0x20])
        expected.append(coordinates.suffix(32))
        #expect(data == expected)
    }

    @Test(
        "The attestation object encodes authenticator data with the shortest CBOR length head",
        arguments: [
            (23, [0x57]),
            (24, [0x58, 0x18]),
            (255, [0x58, 0xFF]),
            (256, [0x59, 0x01, 0x00]),
        ] as [(Int, [UInt8])]
    )
    func attestationObject(length: Int, head: [UInt8]) {
        let authenticatorData = Data(repeating: 0x42, count: length)

        let object = WebAuthnEncoding.noneAttestationObject(authenticatorData: authenticatorData)

        var expected = Data([0xA3, 0x63])
        expected.append(Data("fmt".utf8))
        expected.append(0x64)
        expected.append(Data("none".utf8))
        expected.append(0x67)
        expected.append(Data("attStmt".utf8))
        expected.append(contentsOf: [0xA0, 0x68])
        expected.append(Data("authData".utf8))
        expected.append(contentsOf: head)
        expected.append(authenticatorData)
        #expect(object == expected)
    }
}
