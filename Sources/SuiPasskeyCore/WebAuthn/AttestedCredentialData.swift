import Foundation

struct AttestedCredentialData: Equatable, Sendable {
    private static let aaguidLength = 16
    private static let credentialIDLengthFieldSize = 2

    let aaguid: Data
    let credentialID: Data
    let publicKey: COSEKey

    init(bytes: ArraySlice<UInt8>) throws(PasskeyError) {
        let headerLength = Self.aaguidLength + Self.credentialIDLengthFieldSize
        guard bytes.count >= headerLength else {
            throw .malformedAuthenticatorData
        }
        let start = bytes.startIndex
        let lengthIndex = start + Self.aaguidLength
        let credentialIDLength = Int(bytes[lengthIndex]) << 8 | Int(bytes[lengthIndex + 1])
        let credentialIDStart = start + headerLength
        guard bytes.count >= headerLength + credentialIDLength else {
            throw .malformedAuthenticatorData
        }
        let publicKeyStart = credentialIDStart + credentialIDLength

        var decoder = CBORDecoder(data: Data(bytes[publicKeyStart...]))
        let publicKeyValue: CBORValue
        do {
            publicKeyValue = try decoder.decodeValue()
        } catch {
            throw .malformedAuthenticatorData
        }

        aaguid = Data(bytes[start..<lengthIndex])
        credentialID = Data(bytes[credentialIDStart..<publicKeyStart])
        publicKey = try COSEKey(cbor: publicKeyValue)
    }
}
