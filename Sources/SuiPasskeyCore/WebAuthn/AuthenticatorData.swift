internal import CryptoKit
import Foundation

/// The authenticator data structure defined in WebAuthn Level 3, section 6.1.
struct AuthenticatorData: Equatable, Sendable {
    private static let relyingPartyIDHashLength = 32
    private static let flagsLength = 1
    private static let signatureCounterLength = 4
    private static let headerLength = relyingPartyIDHashLength + flagsLength + signatureCounterLength

    let relyingPartyIDHash: Data
    let flags: AuthenticatorFlags
    let signatureCounter: UInt32
    let attestedCredentialData: AttestedCredentialData?

    init(rawValue: Data) throws(PasskeyError) {
        let bytes = [UInt8](rawValue)
        guard bytes.count >= Self.headerLength else {
            throw .malformedAuthenticatorData
        }
        let flagsIndex = Self.relyingPartyIDHashLength
        relyingPartyIDHash = Data(bytes[..<flagsIndex])
        flags = AuthenticatorFlags(rawValue: bytes[flagsIndex])
        signatureCounter = bytes[(flagsIndex + Self.flagsLength)..<Self.headerLength].reduce(0) { $0 << 8 | UInt32($1) }

        var remainder = bytes[Self.headerLength...]
        if flags.contains(.attestedCredentialData) {
            attestedCredentialData = try AttestedCredentialData(consuming: &remainder)
        } else {
            attestedCredentialData = nil
        }
        if flags.contains(.extensionData) {
            try Self.skipExtensions(in: &remainder)
        }
        guard remainder.isEmpty else {
            throw .malformedAuthenticatorData
        }
    }

    func validate(relyingPartyID: String) throws(PasskeyError) {
        guard relyingPartyIDHash == Data(SHA256.hash(data: Data(relyingPartyID.utf8))) else {
            throw .relyingPartyMismatch
        }
        guard flags.contains(.userPresent) else {
            throw .userNotPresent
        }
        guard flags.contains(.userVerified) else {
            throw .userNotVerified
        }
    }

    private static func skipExtensions(in bytes: inout ArraySlice<UInt8>) throws(PasskeyError) {
        var decoder = CBORDecoder(data: Data(bytes))
        guard case .map = try? decoder.decodeValue() else {
            throw .malformedAuthenticatorData
        }
        bytes = bytes.dropFirst(decoder.consumedByteCount)
    }
}
