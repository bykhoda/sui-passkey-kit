import Foundation
@testable import SuiPasskeyCore
import SuiPasskeyTestSupport
import Testing

@Suite("WebAuthn authenticator data", .tags(.security))
struct AuthenticatorDataTests {
    private static let vectors = ConformanceVectors.shared
    private static let assertionData = vectors.signing[0].authenticatorData
    private static let registrationData = vectors.registration.authenticatorData
    private static let header = registrationData.prefix(37)
    private static let aaguid = Data(repeating: 0, count: 16)
    private static let extensionMap = Data([0xA1, 0x01, 0x02])

    @Test("Parses the header of assertion authenticator data", .tags(.conformance))
    func parsesAssertionHeader() throws {
        let authenticatorData = try AuthenticatorData(rawValue: Self.assertionData)

        #expect(authenticatorData.flags == [.userPresent, .userVerified])
        #expect(authenticatorData.signatureCounter == 1)
        #expect(authenticatorData.attestedCredentialData == nil)
    }

    @Test("Accepts extensions announced by the ED flag")
    func acceptsAnnouncedExtensions() throws {
        let withExtensions = Self.withFlag(.extensionData, in: Self.assertionData) + Self.extensionMap
        let authenticatorData = try AuthenticatorData(rawValue: withExtensions)

        #expect(authenticatorData.flags.contains(.extensionData))
    }

    @Test("Accepts extensions after attested credential data")
    func acceptsExtensionsAfterCredential() throws {
        let withExtensions = Self.withFlag(.extensionData, in: Self.registrationData) + Self.extensionMap
        let authenticatorData = try AuthenticatorData(rawValue: withExtensions)

        #expect(authenticatorData.attestedCredentialData?.credentialID == Self.vectors.credentialID)
    }

    @Test("Rejects malformed layouts", arguments: AuthenticatorDataTests.malformedLayouts)
    func rejectsMalformedLayout(layout: Layout) {
        #expect(throws: PasskeyError.malformedAuthenticatorData) {
            try AuthenticatorData(rawValue: layout.bytes)
        }
    }
}

extension AuthenticatorDataTests {
    struct Layout: Sendable, CustomStringConvertible {
        let name: String
        let bytes: Data

        var description: String {
            name
        }
    }

    static let malformedLayouts: [Layout] = [
        Layout(name: "shorter than the fixed header", bytes: assertionData.dropLast()),
        Layout(name: "trailing bytes without the ED flag", bytes: assertionData + extensionMap),
        Layout(name: "trailing bytes after the credential", bytes: registrationData + Data([0x00])),
        Layout(name: "ED flag without extensions", bytes: withFlag(.extensionData, in: assertionData)),
        Layout(
            name: "extensions that are not a map",
            bytes: withFlag(.extensionData, in: assertionData) + Data([0x01])
        ),
        Layout(
            name: "trailing bytes after the extensions",
            bytes: withFlag(.extensionData, in: assertionData) + extensionMap + Data([0x00])
        ),
        Layout(name: "truncated credential header", bytes: header + aaguid.prefix(10)),
        Layout(
            name: "credential ID longer than the data",
            bytes: header + aaguid + Data([0xFF, 0xFF]) + Data(repeating: 0, count: 16)
        ),
        Layout(
            name: "credential ID over 1023 bytes",
            bytes: header + aaguid + Data([0x04, 0x00]) + Data(repeating: 0, count: 1024) + vectors.registration.coseKey
        ),
        Layout(name: "public key that is not CBOR", bytes: header + aaguid + Data([0x00, 0x01, 0xAA, 0xFF])),
    ]

    private static func withFlag(_ flag: AuthenticatorFlags, in authenticatorData: Data) -> Data {
        let flagsOffset = 32
        let flags = authenticatorData[authenticatorData.startIndex + flagsOffset]
        return authenticatorData.replacingByte(at: flagsOffset, with: flags | flag.rawValue)
    }
}
