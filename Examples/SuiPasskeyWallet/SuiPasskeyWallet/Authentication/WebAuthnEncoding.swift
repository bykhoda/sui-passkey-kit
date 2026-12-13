import CryptoKit
import Foundation

/// Builds the WebAuthn structures a platform authenticator returns: authenticator data, a `none` attestation
/// object with a COSE P-256 key, and client data JSON.
enum WebAuthnEncoding {
    private static let aaguidLength = 16
    private static let coordinateLength = 32

    private enum MajorType: UInt8 {
        case byteString = 2
        case textString = 3
    }

    static func authenticatorData(relyingPartyID: String, flags: UInt8, signatureCounter: UInt32 = 0) -> Data {
        Data(SHA256.hash(data: Data(relyingPartyID.utf8))) + [flags] + bigEndianBytes(of: signatureCounter)
    }

    static func attestedCredentialData(credentialID: Data, publicKey: P256.Signing.PublicKey) -> Data {
        guard let length = UInt16(exactly: credentialID.count) else {
            preconditionFailure("A credential ID is at most \(UInt16.max) bytes long")
        }
        return Data(count: aaguidLength) + bigEndianBytes(of: length) + credentialID + coseKey(publicKey)
    }

    static func noneAttestationObject(authenticatorData: Data) -> Data {
        let mapOfThreeEntries: UInt8 = 0xA3
        let emptyMap: UInt8 = 0xA0
        return Data([mapOfThreeEntries])
            + textString("fmt") + textString("none")
            + textString("attStmt") + [emptyMap]
            + textString("authData") + byteString(authenticatorData)
    }

    static func clientDataJSON(type: String, challenge: Data, relyingPartyID: String) -> Data {
        let challenge = challenge.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        return Data(
            #"{"type":"\#(type)","challenge":"\#(challenge)","origin":"https://\#(relyingPartyID)","crossOrigin":false}"#.utf8
        )
    }

    /// The COSE_Key map `{1: 2, 3: -7, -1: 1, -2: x, -3: y}` of an EC2 P-256 key for ES256.
    private static func coseKey(_ publicKey: P256.Signing.PublicKey) -> Data {
        let coordinates = publicKey.rawRepresentation
        let header = Data([0xA5, 0x01, 0x02, 0x03, 0x26, 0x20, 0x01])
        return header
            + [0x21] + byteString(coordinates.prefix(coordinateLength))
            + [0x22] + byteString(coordinates.suffix(coordinateLength))
    }

    private static func textString(_ string: String) -> Data {
        let bytes = Data(string.utf8)
        return head(.textString, length: bytes.count) + bytes
    }

    private static func byteString(_ bytes: Data) -> Data {
        head(.byteString, length: bytes.count) + bytes
    }

    private static func head(_ majorType: MajorType, length: Int) -> Data {
        let type = majorType.rawValue << 5
        switch length {
        case ..<24:
            return Data([type | UInt8(length)])
        case ..<0x100:
            return Data([type | 24, UInt8(length)])
        case ..<0x10000:
            return Data([type | 25]) + bigEndianBytes(of: UInt16(length))
        default:
            preconditionFailure("WebAuthn structures are shorter than 64 KiB")
        }
    }

    private static func bigEndianBytes<Integer: FixedWidthInteger>(of value: Integer) -> Data {
        withUnsafeBytes(of: value.bigEndian) { Data($0) }
    }
}
