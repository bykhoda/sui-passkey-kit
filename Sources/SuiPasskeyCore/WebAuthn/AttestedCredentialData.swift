import Foundation

/// The attested credential data embedded in registration authenticator data (WebAuthn Level 3, section 6.5.2).
struct AttestedCredentialData: Equatable, Sendable {
    private static let aaguidLength = 16
    private static let credentialIDLengthFieldSize = 2
    private static let headerLength = aaguidLength + credentialIDLengthFieldSize
    private static let maximumCredentialIDLength = 1023

    let aaguid: Data
    let credentialID: Data
    let publicKey: COSEKey

    /// Parses attested credential data from the front of `bytes` and leaves the unread suffix in it.
    init(consuming bytes: inout ArraySlice<UInt8>) throws(PasskeyError) {
        guard bytes.count >= Self.headerLength else {
            throw .malformedAuthenticatorData
        }
        let start = bytes.startIndex
        let lengthIndex = start + Self.aaguidLength
        let credentialIDLength = Int(bytes[lengthIndex]) << 8 | Int(bytes[lengthIndex + 1])
        guard
            credentialIDLength <= Self.maximumCredentialIDLength,
            bytes.count >= Self.headerLength + credentialIDLength
        else {
            throw .malformedAuthenticatorData
        }
        let credentialIDStart = start + Self.headerLength
        let publicKeyStart = credentialIDStart + credentialIDLength

        var decoder = CBORDecoder(data: Data(bytes[publicKeyStart...]))
        guard let publicKeyValue = try? decoder.decodeValue() else {
            throw .malformedAuthenticatorData
        }

        aaguid = Data(bytes[start..<lengthIndex])
        credentialID = Data(bytes[credentialIDStart..<publicKeyStart])
        publicKey = try COSEKey(cbor: publicKeyValue)
        bytes = bytes[(publicKeyStart + decoder.consumedByteCount)...]
    }
}
